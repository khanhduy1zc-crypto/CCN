extends Node2D

# Render-only: all scouting lifecycle belongs to ScoutTracker0221.
# This node never retains a freed actor or marker of a previous map.
func _draw() -> void:
	var game = get_parent()
	if game == null or game.player == null:
		return
	var player_at: Vector2 = game.player.position
	if game.player.mouse_aim_enabled and not game.is_dialog_open():
		var aim: Vector2 = DirectionResolver0212.normalize_or(game.player.facing)
		var angle: float = aim.angle()
		draw_arc(player_at, 20.0, angle - 0.38, angle + 0.38, 10, Color(0.85, 0.96, 0.88, 0.52), 1.8, true)
		var tip: Vector2 = player_at + aim * 24.5
		var side: Vector2 = Vector2(-aim.y, aim.x)
		draw_colored_polygon(PackedVector2Array([tip, tip - aim * 5.0 + side * 3.0, tip - aim * 5.0 - side * 3.0]), Color(0.92, 0.99, 0.92, 0.70))
	if game.save_data.cultivation.absorbing:
		var now: float = float(Time.get_ticks_msec()) * 0.001
		for index in range(7):
			var theta: float = now * 2.0 + float(index) * TAU / 7.0
			var at: Vector2 = player_at + Vector2(cos(theta) * 24.0, sin(theta) * 10.0 - 24.0)
			draw_circle(at, 2.4, Color(0.55, 0.96, 0.8, 0.85))
	if game.gu_system.shield_active:
		var fraction: float = game.gu_system.shield_hp / maxf(1.0, game.gu_system.shield_max_hp)
		var pulse: float = game.gu_system.shield_flash
		var color: Color = Color(0.36, 0.99, 0.70, 0.62 + pulse)
		# Narrow body silhouette, not a huge spherical force-field.
		var silhouette: PackedVector2Array = PackedVector2Array([
			player_at + Vector2(-10, -51), player_at + Vector2(-16, -45),
			player_at + Vector2(-16, -23), player_at + Vector2(-11, -12),
			player_at + Vector2(11, -12), player_at + Vector2(16, -23),
			player_at + Vector2(16, -45), player_at + Vector2(10, -51),
			player_at + Vector2(-10, -51)
		])
		draw_polyline(silhouette, color, 2.0, true)
		draw_line(player_at + Vector2(-16, -57), player_at + Vector2(-16 + fraction * 32.0, -57), color, 3.0)
	if game.scout_tracker.active():
		for marker in game.scout_tracker.visible_markers(game):
			var target: Vector2 = marker["position"]
			var color: Color = Color(1.0, 0.51, 0.36, 0.87) if bool(marker["danger"]) else (Color(0.97, 0.77, 0.44, 0.87) if str(marker["kind"]) == "enemy" else Color(0.47, 0.92, 0.62, 0.86))
			draw_arc(target + Vector2(0, -30), 22.0, 0, TAU, 24, color, 1.8, true)
			if bool(marker["danger"]):
				draw_line(target + Vector2(-6, -56), target + Vector2(6, -56), color, 2.0)
		var danger: Vector2 = game.scout_tracker.last_danger_direction
		if danger.length_squared() > 0.01:
			var tip: Vector2 = player_at + danger * 80.0 + Vector2(0, -36)
			var side: Vector2 = Vector2(-danger.y, danger.x)
			draw_colored_polygon(PackedVector2Array([tip, tip - danger * 16.0 + side * 6.0, tip - danger * 16.0 - side * 6.0]), Color(1.0, 0.64, 0.37, 0.72))
