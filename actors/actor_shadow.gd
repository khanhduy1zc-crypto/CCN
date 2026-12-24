extends Node2D
class_name ActorGroundShadow

# Stage 4: shared layered ground-contact shadow for hero, NPCs and mobs.
# Three stacked ellipses (wide faint halo, mid tone, dark contact core) read
# as soft grounding on grass, dirt and stone alike, replacing the old single
# flat polygon. Purely visual: position, collision and Y-sort are untouched.
var radius_x: float = 18.0
var radius_y: float = 8.0
var strength: float = 1.0
var _altitude_ratio: float = 0.0
var _stride_pulse: float = 0.0

func configure(p_radius_x: float, p_radius_y: float, p_strength: float = 1.0) -> void:
	name = "shadow"
	radius_x = p_radius_x
	radius_y = p_radius_y
	strength = p_strength
	queue_redraw()

# ratio 0 = on the ground, ~0.45 = high flight: shadow shrinks and fades so
# altitude is readable without moving the actor's ground anchor.
func set_altitude_ratio(ratio: float) -> void:
	var clamped: float = clampf(ratio, 0.0, 0.6)
	if absf(clamped - _altitude_ratio) > 0.005:
		_altitude_ratio = clamped
		queue_redraw()

# pulse 0 = feet planted (widest/darkest), 1 = mid-stride bob (narrower and
# lighter), synced by callers to their existing gait bob.
func set_stride_pulse(pulse: float) -> void:
	var clamped: float = clampf(pulse, 0.0, 1.0)
	if absf(clamped - _stride_pulse) > 0.02:
		_stride_pulse = clamped
		queue_redraw()

func _draw() -> void:
	var shrink: float = (1.0 - _altitude_ratio) * (1.0 - 0.10 * _stride_pulse)
	var fade: float = strength * (1.0 - _altitude_ratio * 0.9) * (1.0 - 0.18 * _stride_pulse)
	if fade <= 0.01 or radius_x <= 0.0:
		return
	var squash: float = radius_y / radius_x
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, squash))
	draw_circle(Vector2.ZERO, radius_x * 1.18 * shrink, Color(0.02, 0.04, 0.03, 0.10 * fade))
	draw_circle(Vector2.ZERO, radius_x * shrink, Color(0.02, 0.04, 0.03, 0.17 * fade))
	draw_circle(Vector2.ZERO, radius_x * 0.70 * shrink, Color(0.015, 0.03, 0.025, 0.20 * fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
