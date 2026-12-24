extends Node2D
class_name DamageFeedback022

var elapsed: float = 0.0
var duration: float = 0.53
var number: int = 0
var accent: Color = Color("e9eee3")
var popup: Label
var is_boss_hit: bool = false

func configure(world_position: Vector2, points: float, boss: bool = false) -> void:
	position = world_position + Vector2(0, -27)
	number = roundi(points)
	accent = Color("f6c47c") if boss else Color("f5e0a6")
	is_boss_hit = boss
	popup = Label.new()
	popup.text = "-%d" % number
	popup.position = Vector2(-28, -25)
	popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup.add_theme_color_override("font_color", accent)
	popup.add_theme_color_override("font_outline_color", Color("172527"))
	popup.add_theme_constant_override("outline_size", 4)
	popup.add_theme_font_size_override("font_size", 20 if boss else 17)
	add_child(popup)
	z_index = 16

func _process(delta: float) -> void:
	elapsed += delta
	popup.position.y -= 22.0 * delta
	popup.modulate = Color(1.0, 1.0, 1.0, clampf((duration - elapsed) / 0.20, 0.0, 1.0))
	# Punch-in scale: overshoot early, settle, so hits feel weighted.
	var pop_t: float = clampf(elapsed / 0.16, 0.0, 1.0)
	var pop_scale: float = 1.0 + 0.45 * sin(pop_t * PI) * (1.0 - pop_t * 0.4)
	if is_boss_hit:
		pop_scale += 0.12
	popup.pivot_offset = Vector2(28.0, 12.0)
	popup.scale = Vector2(pop_scale, pop_scale)
	queue_redraw()
	if elapsed >= duration:
		queue_free()

func _draw() -> void:
	var a: float = clampf(1.0 - elapsed / duration, 0.0, 1.0)
	var t: float = clampf(elapsed / duration, 0.0, 1.0)
	var ring_r: float = lerpf(6.0, 30.0 if is_boss_hit else 24.0, 1.0 - (1.0 - t) * (1.0 - t))
	draw_arc(Vector2(0.0, -6.0), ring_r, 0.0, TAU, 24, Color(accent.r, accent.g, accent.b, a * 0.55), 2.2, true)
	if is_boss_hit:
		draw_arc(Vector2(0.0, -6.0), ring_r * 0.68, 0.0, TAU, 20, Color(1.0, 0.92, 0.70, a * 0.7), 1.6, true)
	draw_circle(Vector2(0.0, -6.0), ring_r * 0.5, Color(accent.r, accent.g, accent.b, a * 0.10))
	for i in range(8):
		var angle: float = TAU * float(i) / 8.0 + 0.2
		var from: Vector2 = Vector2(0.0, -6.0) + Vector2.from_angle(angle) * (7.0 + elapsed * 30.0)
		var to: Vector2 = from + Vector2.from_angle(angle) * (9.0 if i % 2 == 0 else 5.5)
		draw_line(from, to, Color(accent.r, accent.g, accent.b, a), 2.0, true)
