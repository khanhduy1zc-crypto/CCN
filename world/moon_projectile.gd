extends Node2D
class_name MoonProjectile021

const DamageMath: GDScript = preload("res://world/damage_resolver.gd")
const SkillFx: GDScript = preload("res://world/gu_skill_fx.gd")
var game
var direction: Vector2 = Vector2.RIGHT
var speed: float = 470.0
var damage: float = 21.0
var life: float = 0.68
var consumed: bool = false
var _trail_timer: float = 0.0
var _age: float = 0.0
var glow_radius: float = 26.0

func _muzzle_fx_name() -> String:
	return "moon_muzzle"

func _impact_fx_name() -> String:
	return "moon_impact"

func _trail_fx_name() -> String:
	return "moon_trail"

func _fx_parent() -> Node:
	if game != null and game.get("actors_root") != null:
		return game.actors_root
	return null

func configure(main: Node, start: Vector2, facing: Vector2, power: float = 21.0) -> void:
	game = main
	position = start
	direction = DirectionResolver0212.normalize_or(facing, Vector2.RIGHT)
	damage = power
	rotation = direction.angle()
	_trail_timer = 0.0
	_age = 0.0
	SkillFx.spawn(_fx_parent(), position, _muzzle_fx_name(), direction)
	# The muzzle is deliberately close to the player; test its initial overlap.
	# Prior v0.21.x spawned 38px ahead and skipped close targets altogether.
	_resolve_segment(position, position + direction * 14.0)

func _resolve_segment(start: Vector2, finish: Vector2) -> void:
	if consumed or game == null or game.area == null:
		return
	var distance: float = start.distance_to(finish)
	var wall_fraction: float = 1.01
	var samples: int = maxi(1, ceili(distance / 6.0))
	for i in range(1, samples + 1):
		var fraction: float = float(i) / float(samples)
		var test_point: Vector2 = start.lerp(finish, fraction)
		if not game.area.is_walkable_world(test_point):
			wall_fraction = fraction
			break
	var nearest_fraction: float = wall_fraction
	var nearest_enemy: Enemy021 = null
	for enemy in game.active_enemies:
		if not is_instance_valid(enemy) or enemy.state == "dead":
			continue
		# Avoid hitting enemies behind the player just because their radius overlaps the muzzle.
		if (enemy.position - start).dot(direction) < -6.0:
			continue
		var radius: float = 55.0 if enemy.is_boss() else 30.0
		var collision_t: float = DamageMath.segment_circle_t(start, finish, enemy.position, radius)
		if collision_t >= 0.0 and collision_t <= nearest_fraction:
			nearest_fraction = collision_t
			nearest_enemy = enemy
	if nearest_enemy != null:
		position = start.lerp(finish, nearest_fraction)
		nearest_enemy.take_hit(damage)
		SkillFx.spawn(_fx_parent(), position, _impact_fx_name(), direction)
		consumed = true
		queue_free()
	elif wall_fraction <= 1.0:
		position = start.lerp(finish, wall_fraction)
		SkillFx.spawn(_fx_parent(), position, _impact_fx_name(), direction)
		consumed = true
		queue_free()
	else:
		position = finish

func _physics_process(delta: float) -> void:
	_age += delta
	if consumed or game == null or game.area == null:
		queue_free()
		return
	_resolve_segment(position, position + direction * speed * delta)
	if consumed:
		return
	_trail_timer += delta
	if _trail_timer >= 0.045:
		_trail_timer = fmod(_trail_timer, 0.045)
		SkillFx.spawn(_fx_parent(), position, _trail_fx_name(), direction)
	life -= delta
	if life <= 0.0:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	var shimmer: Color = Color(0.62, 0.95, 0.98, 0.95)
	# Layered halo (kept translucent so the crescent stays the readable core).
	var pulse: float = 1.0 + 0.08 * sin(_age * 24.0)
	for i in range(3):
		draw_circle(Vector2.ZERO, glow_radius * pulse * (1.0 - 0.27 * float(i)), Color(0.35, 0.85, 0.98, 0.06 + 0.045 * float(i)))
	# Tapered gradient tail: three segments fading out behind the blade.
	for i in range(3):
		var seg_from: Vector2 = Vector2(-8.0 - float(i) * 15.0, 0.0)
		var seg_to: Vector2 = Vector2(-23.0 - float(i) * 15.0, sin(_age * 18.0 + float(i)) * 1.6)
		draw_line(seg_from, seg_to, Color(0.31, 0.70, 0.92, 0.52 - float(i) * 0.15), 6.0 - float(i) * 1.7, true)
	draw_arc(Vector2.ZERO, 23.0, -1.25, 1.25, 15, shimmer, 5.0, true)
	draw_arc(Vector2.ZERO, 18.0, -0.92, 0.92, 14, Color(0.94, 1.0, 1.0), 2.5, true)
	draw_arc(Vector2(-4.0, 0.0), 14.0, -1.05, 1.05, 12, Color(0.50, 0.90, 0.98, 0.45), 2.0, true)
	# Two sparkles orbiting the crescent.
	for i in range(2):
		var orbit_a: float = _age * 9.0 + float(i) * PI
		var spark_pos: Vector2 = Vector2(cos(orbit_a) * 20.0, sin(orbit_a) * 12.0)
		draw_circle(spark_pos, 1.9, Color(0.92, 1.0, 1.0, 0.9))
		draw_line(spark_pos + Vector2(-4.0, 0.0), spark_pos + Vector2(4.0, 0.0), Color(0.70, 0.96, 1.0, 0.65), 1.4, true)
