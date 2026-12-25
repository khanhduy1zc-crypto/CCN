extends Node2D
class_name AttackFx021

var direction: Vector2 = Vector2.RIGHT
var life: float = 0.25
var max_life: float = 0.25
var fx_type: String = "punch"
var empowered: bool = false
var spark_count: int = 5
var _seed: float = 0.0

func configure(at: Vector2, direction_value: Vector2, effect: String, is_empowered: bool = false) -> void:
	position = at
	direction = direction_value.normalized() if direction_value.length_squared() > 0.001 else Vector2.RIGHT
	fx_type = effect
	empowered = is_empowered
	max_life = 0.28 if effect == "kick" else 0.22
	if empowered:
		max_life += 0.04
	life = max_life
	spark_count = 9 if empowered else 5
	_seed = randf_range(0.0, TAU)

func _process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	var angle: float = direction.angle()
	var fade: float = life / max_life
	var length: float = 64.0 if fx_type == "kick" else (44.0 if fx_type == "punch_2" else 38.0)
	var color: Color = Color(0.98, 0.86, 0.45, fade * 0.88) if fx_type == "kick" else (Color(0.62, 0.96, 0.95, fade * 0.85) if fx_type == "punch_2" else Color(0.78, 0.96, 0.86, fade * 0.8))
	var flip_dir: float = -1.0 if fx_type == "punch_2" else 1.0
	var progress: float = 1.0 - fade
	for i in range(3):
		var a: float = angle + flip_dir * (-0.65 + float(i) * 0.36)
		var midpoint: Vector2 = Vector2.from_angle(a) * (18.0 + float(i) * 10.0)
		var arc_r: float = length * (0.45 + 0.15 * float(i)) * (0.82 + 0.30 * progress)
		# Wide translucent underlay reads as glow; bright core stays on top.
		draw_arc(midpoint, arc_r, a - 0.7, a + 0.45, 14, Color(color.r, color.g, color.b, fade * 0.20), 8.0, true)
		draw_arc(midpoint, arc_r, a - 0.7, a + 0.45, 14, color, 3.0 if fx_type == "kick" else 2.5, true)
		draw_arc(midpoint, arc_r * 0.97, a - 0.55, a + 0.32, 12, Color(1.0, 1.0, 1.0, fade * 0.55), 1.2, true)
	# Sparks flung along the swing direction, deterministic per swing.
	for i in range(spark_count):
		var spark_a: float = angle + flip_dir * (-0.7 + 1.4 * float(i) / float(maxi(1, spark_count - 1))) + sin(_seed + float(i) * 1.7) * 0.08
		var spark_r: float = (26.0 + float(i % 3) * 13.0) * (0.55 + 0.75 * progress)
		var spark_pos: Vector2 = Vector2.from_angle(spark_a) * spark_r
		var spark_col: Color = Color(1.0, 0.78, 0.30, fade * 0.9) if empowered else Color(color.r, color.g, color.b, fade * 0.85)
		draw_line(spark_pos, spark_pos + Vector2.from_angle(spark_a) * (6.0 + 5.0 * progress), spark_col, 1.8, true)
		draw_circle(spark_pos, 1.5, Color(1.0, 1.0, 1.0, fade * 0.8))
	if empowered:
		var outer_amber: Color = Color(1.0, 0.72, 0.20, fade * 0.90)
		var outer_bronze: Color = Color(0.86, 0.44, 0.10, fade * 0.68)
		for i in range(2):
			var a: float = angle + flip_dir * (-0.42 + float(i) * 0.54)
			var shock_mid: Vector2 = Vector2.from_angle(a) * (24.0 + float(i) * 12.0)
			var shock_r: float = length * (0.68 + 0.18 * float(i))
			draw_arc(shock_mid, shock_r, a - 0.78, a + 0.52, 16, outer_bronze, 5.5, true)
			draw_arc(shock_mid, shock_r * 0.95, a - 0.70, a + 0.46, 16, outer_amber, 3.2, true)
