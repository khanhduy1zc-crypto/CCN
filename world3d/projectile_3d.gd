extends Node3D
class_name Projectile3D

const GuVfx3D := preload("res://world3d/gu_vfx_3d.gd")

var game: Node = null
var kind: String = "moon"
var direction: Vector3 = Vector3.FORWARD
var speed: float = 24.0
var damage: float = 21.0
var life: float = 0.72
var launch_y: float = 0.0
var consumed: bool = false

var _trail_timer: float = 0.0
var _spin_clock: float = 0.0
var _visual_root: Node3D = null
var _light: OmniLight3D = null

## Configures the 3D projectile with owner game node, spawn position, aim direction, kind ("moon" or "fire"), and damage power.
func configure(main: Node, start: Vector3, aim_dir: Vector3, fx_kind: String = "moon", power: float = 21.0) -> void:
	game = main
	kind = fx_kind if fx_kind in ["moon", "fire"] else "moon"
	damage = power
	launch_y = start.y
	var flat: Vector3 = Vector3(aim_dir.x, 0.0, aim_dir.z)
	direction = flat.normalized() if flat.length_squared() > 0.0001 else Vector3.FORWARD
	speed = 24.0 if kind == "moon" else 21.0
	life = 0.72 if kind == "moon" else 0.90
	consumed = false
	_trail_timer = 0.0
	_spin_clock = 0.0

	var initial_y: float = maxf(launch_y, _terrain_height(start.x, start.z) + 0.95)
	position = Vector3(start.x, initial_y, start.z)
	rotation.y = atan2(-direction.x, -direction.z)

	_build_visuals()
	GuVfx3D.spawn(_fx_parent(), position, "%s_muzzle" % kind, direction)
	_resolve_segment(position, position + direction * 0.45)

func _fx_parent() -> Node:
	if game != null:
		var root: Variant = game.get("vfx_root")
		if root is Node:
			return root
		var actors: Variant = game.get("actors_root")
		if actors is Node:
			return actors
	if get_parent() != null:
		return get_parent()
	return game

func _terrain_height(x: float, z: float) -> float:
	if game != null:
		var world_node: Variant = game.get("world")
		if world_node == null:
			world_node = game.get("area")
		if world_node != null and world_node.has_method("get_terrain_height"):
			return float(world_node.call("get_terrain_height", x, z))
	return launch_y - 0.95

func _build_visuals() -> void:
	if _visual_root != null and is_instance_valid(_visual_root):
		_visual_root.queue_free()
	_visual_root = Node3D.new()
	add_child(_visual_root)

	if kind == "moon":
		_build_moon_mesh()
	else:
		_build_fire_mesh()

func _make_glow_mat(color: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = Color(color.r, color.g, color.b)
	mat.emission_energy_multiplier = energy
	return mat

func _build_moon_mesh() -> void:
	var outer_col := Color(0.55, 0.94, 1.0, 0.94)
	var core_col := Color(0.95, 1.0, 1.0, 0.98)
	var seg_count: int = 7
	var arc_span: float = 2.15
	var radius: float = 0.56
	for i in range(seg_count):
		var frac: float = float(i) / float(seg_count - 1)
		var angle: float = lerpf(-arc_span * 0.5, arc_span * 0.5, frac)
		var taper: float = 1.0 - absf(frac * 2.0 - 1.0) * 0.65
		var seg := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.24, 0.05 * taper, 0.14 * taper)
		seg.mesh = box
		seg.position = Vector3(sin(angle) * radius, 0.0, -cos(angle) * radius * 0.72)
		seg.rotation.y = -angle
		seg.material_override = _make_glow_mat(outer_col, 2.8)
		_visual_root.add_child(seg)

	var core_ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.34
	torus.outer_radius = 0.43
	core_ring.mesh = torus
	core_ring.scale = Vector3(1.0, 0.35, 0.85)
	core_ring.material_override = _make_glow_mat(core_col, 3.2)
	_visual_root.add_child(core_ring)

	_light = OmniLight3D.new()
	_light.light_color = Color(0.55, 0.94, 1.0)
	_light.light_energy = 1.6
	_light.omni_range = 3.6
	_visual_root.add_child(_light)

func _build_fire_mesh() -> void:
	var outer_col := Color(0.96, 0.30, 0.08, 0.92)
	var mid_col := Color(1.0, 0.62, 0.14, 0.96)
	var core_col := Color(1.0, 0.94, 0.54, 0.99)

	var outer_cone := MeshInstance3D.new()
	var c1 := CylinderMesh.new()
	c1.top_radius = 0.0
	c1.bottom_radius = 0.24
	c1.height = 0.95
	c1.radial_segments = 10
	outer_cone.mesh = c1
	outer_cone.rotation.x = PI * 0.5
	outer_cone.material_override = _make_glow_mat(outer_col, 2.6)
	_visual_root.add_child(outer_cone)

	var core_cone := MeshInstance3D.new()
	var c2 := CylinderMesh.new()
	c2.top_radius = 0.0
	c2.bottom_radius = 0.13
	c2.height = 0.64
	c2.radial_segments = 8
	core_cone.mesh = c2
	core_cone.position = Vector3(0.0, 0.0, -0.08)
	core_cone.rotation.x = PI * 0.5
	core_cone.material_override = _make_glow_mat(core_col, 3.4)
	_visual_root.add_child(core_cone)

	var tail := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.15
	sphere.height = 0.30
	tail.mesh = sphere
	tail.position = Vector3(0.0, 0.0, 0.32)
	tail.material_override = _make_glow_mat(mid_col, 2.8)
	_visual_root.add_child(tail)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.58, 0.18)
	_light.light_energy = 2.4
	_light.omni_range = 4.6
	_visual_root.add_child(_light)

func _physics_process(delta: float) -> void:
	if consumed or game == null:
		queue_free()
		return

	_spin_clock += delta
	if _visual_root != null:
		if kind == "moon":
			_visual_root.rotation.y += delta * 18.0
		else:
			_visual_root.rotation.z += delta * 14.0
			var pulse: float = 1.0 + sin(_spin_clock * 32.0) * 0.08
			_visual_root.scale = Vector3(pulse, pulse, 1.0)

	var prev_pos: Vector3 = position
	var next_xz: Vector3 = prev_pos + direction * speed * delta
	var next_y: float = maxf(launch_y, _terrain_height(next_xz.x, next_xz.z) + 0.95)
	var next_pos: Vector3 = Vector3(next_xz.x, next_y, next_xz.z)

	_resolve_segment(prev_pos, next_pos)
	if consumed:
		return

	_trail_timer += delta
	if _trail_timer >= 0.045:
		_trail_timer = fmod(_trail_timer, 0.045)
		GuVfx3D.spawn(_fx_parent(), position, "%s_trail" % kind, direction)

	life -= delta
	if life <= 0.0:
		queue_free()

func _is_enemy_boss(enemy: Node) -> bool:
	if enemy.has_method("is_boss"):
		return bool(enemy.call("is_boss"))
	return false

func _segment_xz_t(start_pos: Vector3, end_pos: Vector3, center: Vector3, radius: float) -> float:
	var a := Vector2(start_pos.x, start_pos.z)
	var b := Vector2(end_pos.x, end_pos.z)
	var c := Vector2(center.x, center.z)
	var ab: Vector2 = b - a
	var ab_len_sq: float = ab.length_squared()
	var t: float = 0.0
	if ab_len_sq > 0.00001:
		t = clampf((c - a).dot(ab) / ab_len_sq, 0.0, 1.0)
	var closest: Vector2 = a + ab * t
	if closest.distance_to(c) < radius:
		return t
	return -1.0

func _collect_ray_excludes() -> Array[RID]:
	var excludes: Array[RID] = []
	if game == null:
		return excludes
	var player_node: Variant = game.get("player")
	if player_node is CollisionObject3D:
		excludes.append((player_node as CollisionObject3D).get_rid())
	var enemies_val: Variant = game.get("active_enemies")
	if enemies_val is Array:
		for enemy in enemies_val:
			if enemy is CollisionObject3D and is_instance_valid(enemy):
				excludes.append((enemy as CollisionObject3D).get_rid())
	return excludes

func _resolve_segment(prev_pos: Vector3, next_pos: Vector3) -> void:
	if consumed or game == null:
		return

	var wall_t: float = 1.01
	var wall_pos: Vector3 = next_pos
	if is_inside_tree() and get_world_3d() != null and prev_pos.distance_squared_to(next_pos) > 0.00001:
		var query := PhysicsRayQueryParameters3D.create(prev_pos, next_pos, 1)
		query.collide_with_bodies = true
		query.collide_with_areas = false
		query.exclude = _collect_ray_excludes()
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			wall_pos = hit["position"]
			var seg_len: float = maxf(prev_pos.distance_to(next_pos), 0.0001)
			wall_t = clampf(prev_pos.distance_to(wall_pos) / seg_len, 0.0, 1.0)

	var nearest_t: float = wall_t
	var nearest_enemy: Node = null
	var enemies_val: Variant = game.get("active_enemies")
	if enemies_val is Array:
		for enemy in enemies_val:
			if not (enemy is Node3D) or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
				continue
			if str(enemy.get("state")) == "dead":
				continue
			var enemy_node: Node3D = enemy
			var enemy_pos: Vector3 = enemy_node.global_position if enemy_node.is_inside_tree() else enemy_node.position
			if (enemy_pos - prev_pos).dot(direction) < -0.45:
				continue
			var mid_y: float = lerpf(prev_pos.y, next_pos.y, 0.5)
			if absf(enemy_pos.y - mid_y) >= 2.5:
				continue
			var hit_radius: float = 2.0 if _is_enemy_boss(enemy_node) else 1.25
			var hit_t: float = _segment_xz_t(prev_pos, next_pos, enemy_pos, hit_radius)
			if hit_t >= 0.0 and hit_t <= nearest_t:
				nearest_t = hit_t
				nearest_enemy = enemy_node

	if nearest_enemy != null:
		position = prev_pos.lerp(next_pos, nearest_t)
		if nearest_enemy.has_method("take_hit"):
			nearest_enemy.call("take_hit", damage)
		GuVfx3D.spawn(_fx_parent(), position, "%s_impact" % kind, direction)
		consumed = true
		queue_free()
	elif wall_t <= 1.0:
		position = wall_pos
		GuVfx3D.spawn(_fx_parent(), position, "%s_impact" % kind, direction)
		consumed = true
		queue_free()
	else:
		position = next_pos
