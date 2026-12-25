extends "res://world/moon_projectile.gd"
class_name FireProjectile0231

# One-target fire arrow. Collision uses the same swept, close-range-safe test
# as MoonProjectile021; only speed, lifetime and visual identity differ.
var ember_clock: float = 0.0

func _init() -> void:
	glow_radius = 30.0

func _muzzle_fx_name() -> String:
	return "fire_muzzle"

func _impact_fx_name() -> String:
	return "fire_impact"

func _trail_fx_name() -> String:
	return "fire_trail"

func configure(main: Node, start: Vector2, facing: Vector2, power: float = 17.0) -> void:
	speed = 405.0
	life = 0.88
	super.configure(main, start, facing, power)

func _physics_process(delta: float) -> void:
	ember_clock += delta
	super._physics_process(delta)

func _draw() -> void:
	# Geometry is in projectile-local coordinates. Node rotation follows aim.
	var wobble: float = sin(ember_clock * 38.0) * 2.0
	var flicker: float = 1.0 + 0.13 * sin(ember_clock * 42.0) + 0.05 * sin(ember_clock * 71.0)
	for i in range(3):
		draw_circle(Vector2.ZERO, glow_radius * flicker * (1.0 - 0.27 * float(i)), Color(0.98, 0.45, 0.10, 0.06 + 0.045 * float(i)))
	# Deterministic ember specks streaming off the tail (no extra nodes).
	for i in range(4):
		var ember_t: float = fmod(ember_clock * 2.6 + float(i) * 0.27, 1.0)
		var ember_pos: Vector2 = Vector2(-18.0 - ember_t * 30.0, sin(float(i) * 2.4 + ember_clock * 9.0) * (2.0 + ember_t * 6.0) - ember_t * 7.0)
		draw_circle(ember_pos, 2.2 * (1.0 - ember_t) + 0.5, Color(1.0, 0.66, 0.20, 0.85 * (1.0 - ember_t)))
	draw_circle(Vector2(-30.0, -6.0 + wobble), 5.0, Color(0.23, 0.20, 0.20, 0.16))
	draw_colored_polygon(PackedVector2Array([
		Vector2(22, 0), Vector2(1, -10), Vector2(-14, -5),
		Vector2(-26, 0), Vector2(-14, 5), Vector2(1, 10)
	]), Color(0.85, 0.19, 0.07, 0.92))
	draw_colored_polygon(PackedVector2Array([
		Vector2(17, 0), Vector2(1, -6),
		Vector2(-13, wobble), Vector2(1, 6)
	]), Color(1.0, 0.57, 0.12, 0.96))
	draw_colored_polygon(PackedVector2Array([
		Vector2(13, 0), Vector2(0, -3),
		Vector2(-7, 0), Vector2(0, 3)
	]), Color(1.0, 0.92, 0.49, 0.99))
	draw_rect(Rect2(Vector2(-30, -2 + wobble), Vector2(4, 4)), Color(1.0, 0.5, 0.15, 0.7))
