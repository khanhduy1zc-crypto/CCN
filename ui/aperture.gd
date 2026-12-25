extends Control
class_name Aperture021

var cultivation: Cultivation021

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.40
	for ring in range(6):
		var rr: float = radius * (1.0 - float(ring) * 0.14)
		draw_circle(center, rr, Color(0.04 + 0.012 * ring, 0.11 + 0.016 * ring, 0.15 + 0.014 * ring))
	draw_arc(center, radius + 3.0, 0.0, TAU, 80, Color(0.45, 0.38, 0.22), 1.5, true)
	draw_arc(center, radius, 0.0, TAU, 80, Color(0.85, 0.70, 0.42), 3.0, true)
	draw_arc(center, radius - 5.0, 0.0, TAU, 80, Color(0.55, 0.85, 0.72, 0.55), 1.2, true)
	for tick in range(12):
		var ta: float = float(tick) / 12.0 * TAU
		draw_line(center + Vector2.from_angle(ta) * (radius - 9.0), center + Vector2.from_angle(ta) * (radius - 4.0), Color(0.85, 0.72, 0.45, 0.8), 1.6, true)
	if cultivation == null:
		return
	var fill_ratio: float = cultivation.essence / maxf(1.0, cultivation.max_essence())
	var water_y: float = center.y + radius * (1.0 - 2.0 * fill_ratio)
	for y in range(int(water_y), int(center.y + radius), 3):
		var dy: float = float(y) - center.y
		var dx: float = sqrt(maxf(0.0, radius * radius - dy * dy))
		draw_line(Vector2(center.x - dx, float(y)), Vector2(center.x + dx, float(y)), Color(0.23, 0.80, 0.68, 0.50), 3.0)
	draw_arc(center, radius + 8, -PI / 2, -PI / 2 + TAU * cultivation.progress / 100.0, 68, Color(0.96, 0.81, 0.46), 5.0, true)
	if cultivation.absorbing:
		for i in range(6):
			var t: float = float(Time.get_ticks_msec()) / 1000.0
			var a: float = float(i) / 6.0 * TAU + t
			draw_circle(center + Vector2.from_angle(a) * (radius + 18.0), 3.0, Color(0.73, 0.96, 0.88))
