extends Node2D
class_name AttackFx021

var direction: Vector2 = Vector2.RIGHT
var life: float = 0.25
var max_life: float = 0.25
var fx_type: String = "punch"

func configure(at: Vector2, direction_value: Vector2, effect: String) -> void:
	position = at
	direction = direction_value.normalized()
	fx_type = effect
	max_life = 0.28 if effect == "kick" else 0.22
	life = max_life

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
	for i in range(3):
		var a: float = angle + flip_dir * (-0.65 + float(i) * 0.36)
		var midpoint: Vector2 = Vector2.from_angle(a) * (18.0 + float(i) * 10.0)
		draw_arc(midpoint, length * (0.45 + 0.15 * float(i)), a - 0.7, a + 0.45, 14, color, 3.0 if fx_type == "kick" else 2.5, true)
