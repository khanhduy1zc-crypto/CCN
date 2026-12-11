extends Node2D
class_name DamageFeedback022

var elapsed: float = 0.0
var duration: float = 0.53
var number: int = 0
var accent: Color = Color("e9eee3")
var popup: Label

func configure(world_position: Vector2, points: float, boss: bool = false) -> void:
	position = world_position + Vector2(0, -27)
	number = roundi(points)
	accent = Color("f6c47c") if boss else Color("f5e0a6")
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
	queue_redraw()
	if elapsed >= duration:
		queue_free()

func _draw() -> void:
	var a: float = clampf(1.0 - elapsed / duration, 0.0, 1.0)
	for i in range(6):
		var angle: float = TAU * float(i) / 6.0
		var from: Vector2 = Vector2.from_angle(angle) * (7.0 + elapsed * 22.0)
		var to: Vector2 = from + Vector2.from_angle(angle) * 9.0
		draw_line(from, to, Color(accent.r,accent.g,accent.b,a), 2.0)
