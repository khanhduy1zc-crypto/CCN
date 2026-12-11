extends Control
class_name Aperture021

var cultivation: Cultivation021

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.40
	draw_circle(center, radius, Color(0.05, 0.13, 0.17))
	draw_arc(center, radius, 0.0, TAU, 70, Color(0.75, 0.6, 0.35), 3.0, true)
	if cultivation == null:
		return
	var fill_ratio: float = cultivation.essence / maxf(1.0, cultivation.max_essence())
	var water_y: float = center.y + radius * (1.0 - 2.0 * fill_ratio)
	for y in range(int(water_y), int(center.y + radius), 3):
		var dy: float = float(y) - center.y
		var dx: float = sqrt(maxf(0.0, radius * radius - dy * dy))
		draw_line(Vector2(center.x - dx, float(y)), Vector2(center.x + dx, float(y)), Color(0.23, 0.76, 0.67, 0.54), 3.0)
	draw_arc(center, radius + 8, -PI / 2, -PI / 2 + TAU * cultivation.progress / 100.0, 68, Color(0.96, 0.81, 0.46), 5.0, true)
	if cultivation.absorbing:
		for i in range(6):
			var t: float = float(Time.get_ticks_msec()) / 1000.0
			var a: float = float(i) / 6.0 * TAU + t
			draw_circle(center + Vector2.from_angle(a) * (radius + 18.0), 3.0, Color(0.73, 0.96, 0.88))
