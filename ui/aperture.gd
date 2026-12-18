extends Control
class_name Aperture021

var cultivation: Cultivation021
var _sea := ColorRect.new()
var _liquid := ShaderMaterial.new()

func _ready() -> void:
	_liquid.shader = preload("res://ui/essence_sea.gdshader")
	_sea.material = _liquid
	_sea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sea.show_behind_parent = true
	add_child(_sea)

func _process(_delta: float) -> void:
	queue_redraw()

func _rank_palette(rank: int) -> Dictionary:
	match clampi(rank, 1, 5):
		1:
			return {
				"sea": Color(0.20, 0.72, 0.62, 0.62),
				"meniscus": Color(0.62, 0.96, 0.86, 0.92),
				"membrane": Color(0.75, 0.60, 0.35, 0.95)
			}
		2:
			return {
				"sea": Color(0.74, 0.24, 0.26, 0.64),
				"meniscus": Color(0.98, 0.58, 0.52, 0.92),
				"membrane": Color(0.78, 0.48, 0.36, 0.95)
			}
		3:
			return {
				"sea": Color(0.74, 0.82, 0.90, 0.64),
				"meniscus": Color(0.96, 0.99, 1.00, 0.94),
				"membrane": Color(0.84, 0.88, 0.94, 0.95)
			}
		4:
			return {
				"sea": Color(0.88, 0.70, 0.24, 0.66),
				"meniscus": Color(1.00, 0.92, 0.58, 0.95),
				"membrane": Color(0.94, 0.78, 0.36, 0.96)
			}
		_:
			return {
				"sea": Color(0.58, 0.34, 0.84, 0.68),
				"meniscus": Color(0.88, 0.72, 1.00, 0.95),
				"membrane": Color(0.82, 0.64, 0.96, 0.96)
			}

func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.40
	var rank: int = int(cultivation.rank) if cultivation != null else 1
	var palette: Dictionary = _rank_palette(rank)
	var t: float = float(Time.get_ticks_msec()) / 1000.0

	_sea.size = Vector2.ONE * (radius - 1.0) * 2.0
	_sea.position = center - _sea.size * 0.5
	_liquid.set_shader_parameter("water", palette["sea"])
	_liquid.set_shader_parameter("crest", palette["meniscus"])
	var ratio := 0.0
	if cultivation != null:
		ratio = clampf(cultivation.essence / maxf(1.0, cultivation.max_essence()), 0.0, 1.0)
	_liquid.set_shader_parameter("fill", ratio)
	for i in 48:
		var dir := Vector2.from_angle(TAU * i / 48.0)
		var tick_length := 6.0 if i % 4 == 0 else 2.0
		draw_line(center + dir * (radius + 11.0), center + dir * (radius + 11.0 + tick_length), palette["membrane"], 1.3, true)
	if cultivation != null:
		for i in 17:
			var phase := fposmod(t * 0.15 + float(i) * 0.37, 1.0)
			var point := Vector2(0.78 * sin(i * 2.4 + 0.2 * sin(t + i)), 1.0 - phase * 2.0)
			if point.length_squared() < 0.82 and phase < ratio:
				var glint: Color = palette["meniscus"]
				glint.a = 0.4 + 0.35 * sin(t * 3.0 + float(i))
				draw_circle(center + point * radius, 1.0 + float(i % 3) * 0.5, glint, true, -1, true)
		draw_arc(center, radius + 9.0, -PI / 2.0, -PI / 2.0 + TAU * cultivation.progress / 100.0, 68, Color(0.96, 0.81, 0.46), 4.5, true)
		if cultivation.absorbing:
			for i in range(6):
				var a: float = float(i) / 6.0 * TAU + t
				draw_circle(center + Vector2.from_angle(a) * (radius + 18.0), 3.0, Color(0.73, 0.96, 0.88))

	# Concentric Cổ Phong aperture membrane rings
	draw_arc(center, radius * 0.93, 0.0, TAU, 64, Color(0.86, 0.76, 0.52, 0.28), 1.2, true)
	draw_arc(center, radius, 0.0, TAU, 72, palette["membrane"], 3.0, true)
	draw_arc(center, radius + 4.0, 0.0, TAU, 72, Color(0.54, 0.45, 0.26, 0.55), 1.2, true)

	# Four cardinal rune ticks
	var tick_col: Color = Color(0.92, 0.80, 0.48, 0.90)
	for k in range(4):
		var ang: float = float(k) * (PI * 0.5)
		var dir: Vector2 = Vector2.from_angle(ang)
		draw_line(center + dir * (radius - 4.0), center + dir * (radius + 7.0), tick_col, 2.0, true)
		draw_circle(center + dir * (radius + 9.5), 2.0, tick_col)
