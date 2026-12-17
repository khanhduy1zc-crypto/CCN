extends Control
class_name Aperture021

var cultivation: Cultivation021

func _process(_delta: float) -> void:
	queue_redraw()

func _rank_palette(rank: int) -> Dictionary:
	match clampi(rank, 1, 5):
		1:
			return {
				"sea": Color(0.20, 0.72, 0.62, 0.62),
				"meniscus": Color(0.62, 0.96, 0.86, 0.92),
				"aura": Color(0.75, 0.58, 0.34, 0.24),
				"membrane": Color(0.75, 0.60, 0.35, 0.95)
			}
		2:
			return {
				"sea": Color(0.74, 0.24, 0.26, 0.64),
				"meniscus": Color(0.98, 0.58, 0.52, 0.92),
				"aura": Color(0.66, 0.30, 0.28, 0.26),
				"membrane": Color(0.78, 0.48, 0.36, 0.95)
			}
		3:
			return {
				"sea": Color(0.74, 0.82, 0.90, 0.64),
				"meniscus": Color(0.96, 0.99, 1.00, 0.94),
				"aura": Color(0.80, 0.88, 0.96, 0.26),
				"membrane": Color(0.84, 0.88, 0.94, 0.95)
			}
		4:
			return {
				"sea": Color(0.88, 0.70, 0.24, 0.66),
				"meniscus": Color(1.00, 0.92, 0.58, 0.95),
				"aura": Color(0.95, 0.78, 0.32, 0.28),
				"membrane": Color(0.94, 0.78, 0.36, 0.96)
			}
		_:
			return {
				"sea": Color(0.58, 0.34, 0.84, 0.68),
				"meniscus": Color(0.88, 0.72, 1.00, 0.95),
				"aura": Color(0.74, 0.50, 0.96, 0.30),
				"membrane": Color(0.82, 0.64, 0.96, 0.96)
			}

func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.40
	var rank: int = int(cultivation.rank) if cultivation != null else 1
	var palette: Dictionary = _rank_palette(rank)
	var t: float = float(Time.get_ticks_msec()) / 1000.0

	draw_circle(center, radius, Color(0.04, 0.10, 0.13))
	draw_circle(center, radius * 0.86, palette["aura"])

	if cultivation != null:
		var fill_ratio: float = clampf(cultivation.essence / maxf(1.0, cultivation.max_essence()), 0.0, 1.0)
		var sea_r: float = maxf(4.0, radius - 1.5)
		if fill_ratio > 0.005:
			var water_y: float = center.y + sea_r * (1.0 - 2.0 * fill_ratio)
			var wave_amp: float = 3.2 * clampf(minf(fill_ratio, 1.0 - fill_ratio) * 6.0, 0.0, 1.0)
			var crest_pts: PackedVector2Array = PackedVector2Array()
			var sea_poly: PackedVector2Array = PackedVector2Array()
			var steps: int = 36
			var half_chord: float = sqrt(maxf(0.0, sea_r * sea_r - (water_y - center.y) * (water_y - center.y)))
			var x_start: float = center.x - half_chord
			var x_end: float = center.x + half_chord
			if half_chord > 1.5:
				for i in range(steps + 1):
					var u: float = float(i) / float(steps)
					var px: float = lerpf(x_start, x_end, u)
					var dx: float = px - center.x
					var max_dy: float = sqrt(maxf(0.0, sea_r * sea_r - dx * dx))
					var wave: float = sin(px * 0.11 + t * 2.6) * wave_amp + cos(px * 0.06 - t * 1.7) * (wave_amp * 0.45)
					var py: float = clampf(water_y + wave, center.y - max_dy, center.y + max_dy)
					var pt := Vector2(px, py)
					crest_pts.append(pt)
					sea_poly.append(pt)
				var a_right: float = atan2(crest_pts[crest_pts.size() - 1].y - center.y, crest_pts[crest_pts.size() - 1].x - center.x)
				var a_left: float = atan2(crest_pts[0].y - center.y, crest_pts[0].x - center.x)
				if a_left < a_right:
					a_left += TAU
				var arc_steps: int = 28
				for j in range(1, arc_steps):
					var ang: float = lerpf(a_right, a_left, float(j) / float(arc_steps))
					sea_poly.append(center + Vector2.from_angle(ang) * sea_r)
				if sea_poly.size() >= 3:
					draw_colored_polygon(sea_poly, palette["sea"])
				if crest_pts.size() >= 2:
					draw_polyline(crest_pts, palette["meniscus"], 2.2, true)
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
