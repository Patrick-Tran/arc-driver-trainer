class_name ArenaBuilder
extends RefCounted
## Builds the ARC 1v1 Battlefield (Events Manual 4.2, Fig. 4-3 and 4-4) from rules.tres.
##
## World frame: metres, origin at the arena centre, +Y up. -Z is the top edge of
## Fig. 4-3 (the Red starting zone side) and +X is the right edge of the figure.

const WORLD_LAYER := 1
const FLOOR_SHADER := preload("res://shaders/floor_grid.gdshader")
const WALL_COLOR := Color(0.38, 0.39, 0.42)
const BUNKER_COLOR := Color(0.13, 0.13, 0.14)
const BUNKER_TOP_COLOR := Color(0.72, 0.58, 0.4)
const ZONE_COLORS: Array[Color] = [Color(0.9, 0.28, 0.3, 0.35), Color(0.24, 0.56, 1.0, 0.35)]


## Fig. 4-3 drawing coordinates (mm from the top-left corner, y downward) to world metres.
static func drawing_to_world(p_mm: Vector2, rules: RulesConfig) -> Vector3:
	return Vector3(p_mm.x - rules.arena_size_mm.x * 0.5, 0.0, p_mm.y - rules.arena_size_mm.y * 0.5) / 1000.0


## Bunker centre-line end points in world metres: [[a0, a1], [b0, b1]].
static func bunker_segments(rules: RulesConfig) -> Array:
	var out := []
	for ends in [rules.bunker_a_ends_mm, rules.bunker_b_ends_mm]:
		var pair: PackedVector2Array = ends
		out.append([drawing_to_world(pair[0], rules), drawing_to_world(pair[1], rules)])
	return out


## Centre of a team's starting zone, facing the arena centre. 0 = Red, 1 = Blue.
static func spawn_transform(rules: RulesConfig, team: int) -> Transform3D:
	var size := rules.arena_size_mm / 1000.0
	var zone := rules.start_zone_size_mm / 1000.0
	var c := Vector3(-(size.x - zone.x) * 0.5, 0.0, -(size.y - zone.y) * 0.5)
	if team == 1:
		c = -c
	# Forward is (-sin(yaw), 0, -cos(yaw)); point it from the zone toward the centre.
	var yaw := atan2(c.x, c.z)
	return Transform3D(Basis(Vector3.UP, yaw), c)


static func build_arc_1v1(parent: Node3D, rules: RulesConfig) -> Node3D:
	var arena := Node3D.new()
	arena.name = "Arena"
	parent.add_child(arena)
	var size := rules.arena_size_mm / 1000.0
	var t := rules.wall_thickness_mm / 1000.0
	var h := rules.wall_height_mm / 1000.0
	_add_floor(arena, size, t)
	# Perimeter wall, just outside the 5 m x 5 m playing area.
	_add_box(arena, "WallNorth", Vector3(size.x + 2.0 * t, h, t), Vector3(0.0, h * 0.5, -(size.y + t) * 0.5), 0.0, WALL_COLOR, rules.wall_friction)
	_add_box(arena, "WallSouth", Vector3(size.x + 2.0 * t, h, t), Vector3(0.0, h * 0.5, (size.y + t) * 0.5), 0.0, WALL_COLOR, rules.wall_friction)
	_add_box(arena, "WallWest", Vector3(t, h, size.y), Vector3(-(size.x + t) * 0.5, h * 0.5, 0.0), 0.0, WALL_COLOR, rules.wall_friction)
	_add_box(arena, "WallEast", Vector3(t, h, size.y), Vector3((size.x + t) * 0.5, h * 0.5, 0.0), 0.0, WALL_COLOR, rules.wall_friction)
	# Starting zones: Red top-left, Blue bottom-right (Fig. 4-2, 4-3).
	var zone := rules.start_zone_size_mm / 1000.0
	for team in 2:
		var centre := spawn_transform(rules, team).origin
		_add_marking(arena, "RedStartZone" if team == 0 else "BlueStartZone", zone, centre + Vector3(0.0, 0.002, 0.0), ZONE_COLORS[team])
	# Bunkers: positions from Fig. 4-3, size from Fig. 4-4.
	var bunker := rules.bunker_size_mm / 1000.0
	var names := ["BunkerA", "BunkerB"]
	var segments := bunker_segments(rules)
	for i in segments.size():
		var a: Vector3 = segments[i][0]
		var b: Vector3 = segments[i][1]
		var centre := (a + b) * 0.5
		var dir := b - a
		var yaw := atan2(-dir.x, -dir.z)
		# Box: thickness x height x length, with the length along the bunker.
		_add_box(arena, names[i], Vector3(bunker.z, bunker.y, bunker.x), centre + Vector3(0.0, bunker.y * 0.5, 0.0), yaw, BUNKER_COLOR, rules.wall_friction)
		_add_visual_box(arena, names[i] + "Top", Vector3(bunker.z * 0.6, 0.006, bunker.x), centre + Vector3(0.0, bunker.y + 0.003, 0.0), yaw, BUNKER_TOP_COLOR)
	return arena


static func _add_floor(arena: Node3D, size: Vector2, wall_t: float) -> void:
	var body := StaticBody3D.new()
	body.name = "Floor"
	body.collision_layer = WORLD_LAYER
	arena.add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x + 2.0 * wall_t + 4.0, 0.2, size.y + 2.0 * wall_t + 4.0)
	shape.shape = box
	shape.position = Vector3(0.0, -0.1, 0.0)
	body.add_child(shape)
	var plane := PlaneMesh.new()
	plane.size = size
	var mat := ShaderMaterial.new()
	mat.shader = FLOOR_SHADER
	plane.material = mat
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "Surface"
	floor_mesh.mesh = plane
	body.add_child(floor_mesh)
	# Dark surround outside the walls.
	var apron := PlaneMesh.new()
	apron.size = Vector2(40.0, 40.0)
	var apron_mat := StandardMaterial3D.new()
	apron_mat.albedo_color = Color(0.07, 0.075, 0.085)
	apron.material = apron_mat
	var apron_mesh := MeshInstance3D.new()
	apron_mesh.name = "Apron"
	apron_mesh.mesh = apron
	apron_mesh.position = Vector3(0.0, -0.004, 0.0)
	body.add_child(apron_mesh)


static func _add_box(parent: Node3D, box_name: String, size: Vector3, pos: Vector3, yaw: float, color: Color, friction: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = box_name
	body.collision_layer = WORLD_LAYER
	body.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	var phys := PhysicsMaterial.new()
	phys.friction = friction
	body.physics_material_override = phys
	parent.add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	_add_visual_box(body, "Mesh", size, Vector3.ZERO, 0.0, color)
	return body


static func _add_visual_box(parent: Node3D, box_name: String, size: Vector3, pos: Vector3, yaw: float, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.75
	mesh.material = mat
	var inst := MeshInstance3D.new()
	inst.name = box_name
	inst.mesh = mesh
	inst.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	parent.add_child(inst)
	return inst


static func _add_marking(parent: Node3D, mark_name: String, size: Vector2, pos: Vector3, color: Color) -> void:
	var plane := PlaneMesh.new()
	plane.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plane.material = mat
	var inst := MeshInstance3D.new()
	inst.name = mark_name
	inst.mesh = plane
	inst.position = pos
	parent.add_child(inst)
