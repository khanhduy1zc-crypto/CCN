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
var empowered: bool = false

var _trail_timer: float = 0.0
var _spin_clock: float = 0.0
var _visual_root: Node3D = null
var _light: OmniLight3D = null
var _glints: Array[MeshInstance3D] = []

## Configures the 3D projectile with owner game node, spawn position, aim direction, kind ("moon" or "fire"), and damage power.
func configure(main: Node, start: Vector3, aim_dir: Vector3, fx_kind: String = "moon", power: float = 21.0, is_empowered: bool = false) -> void:
	game = main
	empowered = is_empowered
	kind = fx_kind if fx_kind in ["moon", "fire"] else "moon"
	damage = power
	launch_y = start.y
	direction = aim_dir.normalized() if aim_dir.length_squared() > 0.0001 else Vector3.FORWARD
	speed = 24.0 if kind == "moon" else 21.0
	life = 0.72 if kind == "moon" else 0.90
	consumed = false
	_trail_timer = 0.0
	_spin_clock = 0.0

	var min_y: float = _terrain_height(start.x, start.z) + 0.25
	position = Vector3(start.x, maxf(start.y, min_y), start.z)
	rotation.y = atan2(-direction.x, -direction.z)
	rotation.x = asin(clampf(direction.y, -1.0, 1.0))

	_build_visuals()
	GuVfx3D.spawn(_fx_parent(), position, "%s_muzzle" % kind, direction, empowered)
	_resolve_segment(position, position + direction * 0.45)

func _fx_parent() -> Node:
	if game != null and is_instance_valid(game):
		var root: Variant = game.get("vfx_root")
		if is_instance_valid(root) and root is Node:
			return root
		var actors: Variant = game.get("actors_root")
		if is_instance_valid(actors) and actors is Node:
			return actors
	if get_parent() != null:
		return get_parent()
	return game if is_instance_valid(game) else null

func _terrain_height(x: float, z: float) -> float:
	if game != null and is_instance_valid(game):
		var world_node: Variant = game.get("world")
		if world_node == null:
			world_node = game.get("area")
		if is_instance_valid(world_node) and world_node.has_method("get_terrain_height"):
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
	for child in _visual_root.get_children():
		if child is MeshInstance3D:
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _make_glow_mat(color: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission = Color(color.r, color.g, color.b)
	mat.emission_energy_multiplier = energy
	return mat

# Soft additive glow so the blade/fireball reads at gameplay distance.
func _add_glow_halo(tint: Color, diameter: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * diameter
	var halo := MeshInstance3D.new()
	halo.mesh = quad
	var mat := _make_glow_mat(tint, 1.7)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = GuVfx3D.halo_texture()
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo.material_override = mat
	_visual_root.add_child(halo)

# Projectile lights share the Gu flash budget: at most four effect lights
# burn at once, however many blades are in the air.
func _add_budget_light(color: Color, energy: float, light_range: float) -> void:
	if is_inside_tree() and get_tree().get_node_count_in_group(&"gu_flash") >= 4:
		return
	_light = OmniLight3D.new()
	_light.add_to_group(&"gu_flash")
	_light.light_color = color
	_light.light_energy = energy
	_light.omni_range = light_range
	_visual_root.add_child(_light)

func _build_moon_mesh() -> void:
	var outer_col := Color(0.12, 0.72, 1.0, 0.94)
	var core_col := Color(0.95, 1.0, 1.0, 0.98)
	var blade := MeshInstance3D.new()
	blade.mesh = GuVfx3D.crescent_mesh(0.82, 2.70, 24, 0.34)
	blade.material_override = _make_glow_mat(outer_col, 2.8)
	_visual_root.add_child(blade)

	var core := MeshInstance3D.new()
	core.mesh = GuVfx3D.crescent_mesh(0.84, 2.55, 24, 0.080)
	core.material_override = _make_glow_mat(core_col, 3.2)
	_visual_root.add_child(core)

	if empowered:
		var gold_edge := MeshInstance3D.new()
		gold_edge.mesh = GuVfx3D.crescent_mesh(0.60, 2.35, 24, 0.055)
		gold_edge.position.z = 0.05
		gold_edge.material_override = _make_glow_mat(Color(1.0, 0.86, 0.46, 0.95), 3.0)
		_visual_root.add_child(gold_edge)

	# Tip glints pulse against the roll so the blade sparkles in flight.
	_glints.clear()
	for side: float in [-1.0, 1.0]:
		var glint := MeshInstance3D.new()
		glint.mesh = GuVfx3D.facet_mesh()
		glint.position = Vector3(side * 0.80, 0.0, -0.18)
		glint.rotation = Vector3(-0.55, 0.0, side * 0.4)
		glint.scale = Vector3(0.05, 0.62, 0.05)
		glint.material_override = _make_glow_mat(Color(1.0, 0.90, 0.60, 0.95) if empowered else Color(0.94, 1.0, 1.0, 0.95), 3.2)
		_visual_root.add_child(glint)
		_glints.append(glint)
	_add_glow_halo(Color(0.45, 0.88, 1.0, 0.30), 2.0 if empowered else 1.78)
	_add_budget_light(Color(0.55, 0.94, 1.0), 1.6, 3.6)

func _build_fire_mesh() -> void:
	# The broad nose leads; three tapered flames stream along local +Z.
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radial_segments = 12
	sphere.rings = 6
	sphere.radius = 0.235
	sphere.height = 0.47
	head.mesh = sphere
	head.scale.z = 1.45
	head.position.z = -0.22
	head.material_override = _make_glow_mat(Color(1.0, 0.94, 0.54), 3.4)
	head.material_override.render_priority = 1
	_visual_root.add_child(head)

	# Overlap the tapered tongues with the core so the spinning tail stays attached.
	for i in range(3):
		var tongue := MeshInstance3D.new()
		tongue.mesh = GuVfx3D.facet_mesh()
		var side := float(i - 1)
		var center := i == 1
		tongue.scale = Vector3(0.58, 1.96, 0.58) if center else Vector3(0.25, 1.06, 0.25)
		tongue.position = Vector3(0.22 * side, 0.0, 0.47 if center else 0.18)
		tongue.rotation = Vector3(PI * 0.5, side * 0.5, 0.0)
		var tint := Color(1.0, 0.41, 0.05, 0.78) if center else Color(0.98, 0.16, 0.06, 0.82)
		tongue.material_override = _make_glow_mat(tint, 2.8)
		_visual_root.add_child(tongue)

	_add_glow_halo(Color(1.0, 0.52, 0.14, 0.26), 1.75)
	_add_budget_light(Color(1.0, 0.58, 0.18), 2.4, 4.6)

func _physics_process(delta: float) -> void:
	if consumed or game == null or not is_instance_valid(game):
		queue_free()
		return

	_spin_clock += delta
	if _visual_root != null:
		if kind == "moon":
			_visual_root.rotation.z = sin(_spin_clock * 15.0) * 0.48
			for gi in range(_glints.size()):
				var pulse_g: float = 0.55 + 0.45 * sin(_spin_clock * 26.0 + float(gi) * PI)
				_glints[gi].scale = Vector3(0.05, 0.62 * pulse_g, 0.05)
		else:
			_visual_root.rotation.z += delta * 14.0
			var pulse: float = 1.0 + sin(_spin_clock * 32.0) * 0.08
			_visual_root.scale = Vector3(pulse, pulse, 1.0)

	var prev_pos: Vector3 = position
	var next_pos: Vector3 = prev_pos + direction * speed * delta
	var terr_y: float = _terrain_height(next_pos.x, next_pos.z)
	if next_pos.y <= terr_y + 0.18:
		var denom: float = maxf(prev_pos.y - next_pos.y, 0.0001)
		var t_terr: float = clampf((prev_pos.y - (terr_y + 0.12)) / denom, 0.0, 1.0)
		var hit_xz: Vector3 = prev_pos.lerp(next_pos, t_terr)
		var hit_pos := Vector3(hit_xz.x, _terrain_height(hit_xz.x, hit_xz.z) + 0.12, hit_xz.z)
		_resolve_segment(prev_pos, hit_pos)
		if not consumed:
			_impact_at(hit_pos, true)
		return

	_resolve_segment(prev_pos, next_pos)
	if consumed:
		return

	_trail_timer += delta
	if _trail_timer >= 0.045:
		_trail_timer = fmod(_trail_timer, 0.045)
		GuVfx3D.spawn(_fx_parent(), position, "%s_trail" % kind, direction, empowered)

	life -= delta
	if life <= 0.0:
		queue_free()

func _is_enemy_boss(enemy: Node) -> bool:
	if enemy.has_method("is_boss"):
		return bool(enemy.call("is_boss"))
	return false

func _segment_3d_t(start_pos: Vector3, end_pos: Vector3, center: Vector3, radius: float) -> float:
	var ab: Vector3 = end_pos - start_pos
	var ab_len_sq: float = ab.length_squared()
	var t: float = 0.0
	if ab_len_sq > 0.00001:
		t = clampf((center - start_pos).dot(ab) / ab_len_sq, 0.0, 1.0)
	var closest: Vector3 = start_pos + ab * t
	if closest.distance_to(center) <= radius:
		return t
	return -1.0

func _segment_enemy_t(start_pos: Vector3, end_pos: Vector3, enemy_pos: Vector3, radius: float, is_boss_enemy: bool) -> float:
	var center: Vector3 = enemy_pos + Vector3(0.0, 1.15 if is_boss_enemy else 0.90, 0.0)
	var ab: Vector3 = end_pos - start_pos
	var ab_len_sq: float = ab.length_squared()
	var t: float = 0.0
	if ab_len_sq > 0.00001:
		t = clampf((center - start_pos).dot(ab) / ab_len_sq, 0.0, 1.0)
	var closest: Vector3 = start_pos + ab * t
	var min_y: float = enemy_pos.y + 0.35
	var max_y: float = enemy_pos.y + (2.35 if is_boss_enemy else 1.75)
	var body_pt := Vector3(enemy_pos.x, clampf(closest.y, min_y, max_y), enemy_pos.z)
	if closest.distance_to(body_pt) <= radius:
		return t
	return -1.0

func _impact_at(hit_pos: Vector3, allow_splash: bool) -> void:
	if consumed:
		return
	position = hit_pos
	var effect := "%s_fizzle" % kind
	if allow_splash and game != null and is_instance_valid(game):
		var enemies_val: Variant = game.get("active_enemies")
		if enemies_val is Array:
			var splash_enemy: Node = null
			var best_dist: float = INF
			var has_space: bool = is_inside_tree() and get_world_3d() != null and get_world_3d().direct_space_state != null
			var ray_excludes: Array[RID] = []
			if has_space:
				ray_excludes = _collect_ray_excludes()
			for enemy in enemies_val:
				if not is_instance_valid(enemy) or not (enemy is Node3D) or enemy.is_queued_for_deletion():
					continue
				if str(enemy.get("state")) == "dead":
					continue
				var enemy_node: Node3D = enemy
				var enemy_pos: Vector3 = enemy_node.global_position if enemy_node.is_inside_tree() else enemy_node.position
				var d: float = minf(enemy_pos.distance_to(hit_pos), (enemy_pos + Vector3(0.0, 0.85, 0.0)).distance_to(hit_pos))
				if d <= 1.95 and d < best_dist:
					if has_space:
						var los_from: Vector3 = hit_pos + Vector3.UP * 0.35
						var los_to: Vector3 = enemy_pos + Vector3.UP * 0.85
						if los_from.distance_squared_to(los_to) > 0.00001:
							var los_q := PhysicsRayQueryParameters3D.create(los_from, los_to, 1)
							los_q.collide_with_bodies = true
							los_q.collide_with_areas = false
							los_q.exclude = ray_excludes
							var los_hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(los_q)
							if not los_hit.is_empty():
								continue
					best_dist = d
					splash_enemy = enemy_node
			if splash_enemy != null and is_instance_valid(splash_enemy) and splash_enemy.has_method("take_hit"):
				splash_enemy.call("take_hit", damage)
				effect = "%s_impact" % kind
	GuVfx3D.spawn(_fx_parent(), position, effect, direction, empowered, _terrain_height(position.x, position.z))
	consumed = true
	queue_free()

func _collect_ray_excludes() -> Array[RID]:
	var excludes: Array[RID] = []
	if game == null or not is_instance_valid(game):
		return excludes
	var player_node: Variant = game.get("player")
	if is_instance_valid(player_node) and player_node is CollisionObject3D:
		excludes.append((player_node as CollisionObject3D).get_rid())
	var enemies_val: Variant = game.get("active_enemies")
	if enemies_val is Array:
		for enemy in enemies_val:
			if is_instance_valid(enemy) and enemy is CollisionObject3D:
				excludes.append((enemy as CollisionObject3D).get_rid())
	return excludes

func _resolve_segment(prev_pos: Vector3, next_pos: Vector3) -> void:
	if consumed or game == null or not is_instance_valid(game):
		return

	var wall_t: float = 1.01
	var wall_pos: Vector3 = next_pos
	var hit_normal: Vector3 = Vector3.UP
	var has_space: bool = is_inside_tree() and get_world_3d() != null and get_world_3d().direct_space_state != null
	var ray_excludes: Array[RID] = []
	if has_space:
		ray_excludes = _collect_ray_excludes()
	if has_space and prev_pos.distance_squared_to(next_pos) > 0.00001:
		var query := PhysicsRayQueryParameters3D.create(prev_pos, next_pos, 1)
		query.collide_with_bodies = true
		query.collide_with_areas = false
		query.exclude = ray_excludes
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			wall_pos = hit["position"]
			hit_normal = hit.get("normal", Vector3.UP)
			var seg_len: float = maxf(prev_pos.distance_to(next_pos), 0.0001)
			wall_t = clampf(prev_pos.distance_to(wall_pos) / seg_len, 0.0, 1.0)

	var nearest_t: float = wall_t
	var nearest_enemy: Node = null
	var enemies_val: Variant = game.get("active_enemies")
	if enemies_val is Array:
		for enemy in enemies_val:
			if not is_instance_valid(enemy) or not (enemy is Node3D) or enemy.is_queued_for_deletion():
				continue
			if str(enemy.get("state")) == "dead":
				continue
			var enemy_node: Node3D = enemy
			var enemy_pos: Vector3 = enemy_node.global_position if enemy_node.is_inside_tree() else enemy_node.position
			var enemy_center: Vector3 = enemy_pos + Vector3(0.0, 0.90, 0.0)
			var back_dot_min: float = -1.10 if prev_pos.y > enemy_pos.y + 1.4 else -0.65
			if (enemy_center - prev_pos).dot(direction) < back_dot_min:
				continue
			var is_boss_enemy: bool = _is_enemy_boss(enemy_node)
			var hit_radius: float = 2.40 if is_boss_enemy else 1.65
			var hit_t: float = _segment_enemy_t(prev_pos, next_pos, enemy_pos, hit_radius, is_boss_enemy)
			if hit_t >= 0.0 and hit_t <= nearest_t:
				if has_space:
					var impact_pt: Vector3 = prev_pos.lerp(next_pos, hit_t)
					if impact_pt.distance_squared_to(enemy_center) > 0.0001:
						var los_q := PhysicsRayQueryParameters3D.create(impact_pt, enemy_center, 1)
						los_q.collide_with_bodies = true
						los_q.collide_with_areas = false
						los_q.exclude = ray_excludes
						var los_hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(los_q)
						if not los_hit.is_empty():
							continue
				nearest_t = hit_t
				nearest_enemy = enemy_node

	if nearest_enemy != null and is_instance_valid(nearest_enemy):
		position = prev_pos.lerp(next_pos, nearest_t)
		if nearest_enemy.has_method("take_hit"):
			nearest_enemy.call("take_hit", damage)
			if kind == "moon" and is_instance_valid(nearest_enemy) and nearest_enemy.has_method("on_moon_contact"):
				nearest_enemy.call("on_moon_contact")
		GuVfx3D.spawn(_fx_parent(), position, "%s_impact" % kind, direction, empowered, _terrain_height(position.x, position.z))
		consumed = true
		queue_free()
	elif wall_t <= 1.0:
		var is_terrain_hit: bool = hit_normal.y >= 0.55 and wall_pos.y <= _terrain_height(wall_pos.x, wall_pos.z) + 0.65
		_impact_at(wall_pos, is_terrain_hit)
	else:
		position = next_pos
