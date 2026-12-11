extends Node2D

# Render-only: all scouting lifecycle belongs to ScoutTracker0221.
# This node never retains a freed actor or marker of a previous map.
func _draw() -> void:
	var game = get_parent()
	if game == null or game.player == null:
		return
	var player_at: Vector2 = game.player.position
	if game.player.mouse_aim_enabled and not game.is_dialog_open():
		_draw_moonlight_aim(player_at, game.player.facing)
	if game.save_data.cultivation.absorbing:
		_draw_absorbing_aura(player_at)
	if game.gu_system != null:
		if game.gu_system.has_buff("strength"):
			_draw_strength_aura(player_at)
		if game.gu_system.has_buff("speed"):
			_draw_speed_aura(player_at)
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

func _draw_moonlight_aim(player_at: Vector2, raw_facing: Vector2) -> void:
	var aim: Vector2 = DirectionResolver0212.normalize_or(raw_facing)
	var angle: float = aim.angle()
	var side: Vector2 = Vector2(-aim.y, aim.x)
	draw_arc(player_at, 21.0, angle - 0.44, angle + 0.44, 14, Color(0.54, 0.90, 0.86, 0.56), 1.6, true)
	draw_arc(player_at, 18.5, angle - 0.25, angle + 0.25, 10, Color(0.84, 0.98, 0.95, 0.64), 1.2, true)
	var tip: Vector2 = player_at + aim * 27.5
	var wing_l: Vector2 = player_at + aim * 20.8 + side * 5.0
	var notch: Vector2 = player_at + aim * 23.0
	var wing_r: Vector2 = player_at + aim * 20.8 - side * 5.0
	draw_colored_polygon(PackedVector2Array([tip, wing_l, notch, wing_r]), Color(0.82, 0.98, 0.95, 0.72))
	draw_polyline(PackedVector2Array([wing_l, tip, wing_r]), Color(0.62, 0.94, 0.90, 0.68), 1.1, true)

func _draw_absorbing_aura(player_at: Vector2) -> void:
	var now: float = float(Time.get_ticks_msec()) * 0.001
	var aperture_center: Vector2 = player_at + Vector2(0.0, -24.0)
	var inner_pulse: float = 0.5 + 0.5 * sin(now * 2.8)
	var core_pts: PackedVector2Array = PackedVector2Array()
	for step in range(19):
		var theta: float = float(step) * TAU / 18.0
		core_pts.append(aperture_center + Vector2(cos(theta) * 8.5, sin(theta) * 4.2))
	draw_polyline(core_pts, Color(0.76, 0.98, 0.92, 0.20 + 0.08 * inner_pulse), 1.0, true)
	for seg in range(3):
		var base_a: float = -now * 1.4 + float(seg) * TAU / 3.0
		var arc_pts: PackedVector2Array = PackedVector2Array()
		for step in range(7):
			var theta: float = base_a + float(step) * (1.25 / 6.0)
			arc_pts.append(aperture_center + Vector2(cos(theta) * 14.5, sin(theta) * 6.8))
		draw_polyline(arc_pts, Color(0.46, 0.93, 0.83, 0.30 + 0.10 * inner_pulse), 1.3, true)
	for index in range(7):
		var theta: float = now * 2.0 + float(index) * TAU / 7.0
		var pulse: float = 0.5 + 0.5 * sin(now * 4.0 + float(index) * 1.1)
		var radius: float = 1.9 + 0.7 * pulse
		var bob: float = sin(now * 3.2 + float(index)) * 1.5
		var at: Vector2 = aperture_center + Vector2(cos(theta) * 24.0, sin(theta) * 10.0 + bob)
		draw_circle(at, radius + 1.8, Color(0.44, 0.92, 0.78, 0.22 + 0.12 * pulse))
		draw_circle(at, radius, Color(0.76, 0.99, 0.91, 0.76 + 0.14 * pulse))
	for wisp in range(4):
		var prog: float = fmod(now * 0.72 + float(wisp) * 0.25, 1.0)
		var theta: float = float(wisp) * (TAU * 0.25) + now * 0.85
		var dist_scale: float = 1.0 - prog
		var fade: float = sin(prog * PI)
		var wisp_at: Vector2 = aperture_center + Vector2(cos(theta) * 28.0 * dist_scale, sin(theta) * 12.0 * dist_scale - prog * 2.0)
		draw_circle(wisp_at, 1.4 + 0.5 * fade, Color(0.68, 0.97, 0.88, 0.52 * fade))

func _draw_strength_aura(player_at: Vector2) -> void:
	var now: float = float(Time.get_ticks_msec()) * 0.001
	var pulse: float = 0.5 + 0.5 * sin(now * 4.2)
	var foot_center: Vector2 = player_at + Vector2(0.0, -5.0)
	var ring_pts: PackedVector2Array = PackedVector2Array()
	var rx: float = 17.5 + 2.2 * pulse
	var ry: float = 7.8 + 1.0 * pulse
	for step in range(25):
		var theta: float = float(step) * TAU / 24.0
		ring_pts.append(foot_center + Vector2(cos(theta) * rx, sin(theta) * ry))
	draw_polyline(ring_pts, Color(0.92, 0.54, 0.16, 0.46 + 0.18 * pulse), 2.0, true)
	for side_sign in [-1.0, 1.0]:
		var shoulder_at: Vector2 = player_at + Vector2(side_sign * 13.0, -30.0)
		var arc_dir: float = 0.0 if side_sign > 0.0 else PI
		draw_arc(shoulder_at, 8.5 + 2.0 * pulse, arc_dir - 0.85, arc_dir + 0.85, 10, Color(1.0, 0.76, 0.24, 0.55 + 0.20 * pulse), 2.2, true)
		draw_circle(shoulder_at + Vector2(side_sign * 2.0, 3.0), 3.0 + 0.8 * pulse, Color(1.0, 0.84, 0.36, 0.24 + 0.12 * pulse))
	for i in range(6):
		var prog: float = fmod(now * 1.15 + float(i) * 0.167, 1.0)
		var sway: float = sin(now * 5.0 + float(i) * 1.7) * 3.5
		var x_off: float = lerpf(-15.0, 15.0, float(i) / 5.0) + sway
		var spark_at: Vector2 = player_at + Vector2(x_off, lerpf(-10.0, -52.0, prog))
		var alpha: float = sin(prog * PI)
		draw_circle(spark_at, 2.2 * (1.0 - 0.3 * prog), Color(1.0, 0.80, 0.26, 0.78 * alpha))

func _draw_speed_aura(player_at: Vector2) -> void:
	var game = get_parent()
	if game == null or game.player == null:
		return
	var now: float = float(Time.get_ticks_msec()) * 0.001
	var foot_center: Vector2 = player_at + Vector2(0.0, -4.0)
	var base_ring: PackedVector2Array = PackedVector2Array()
	for step in range(25):
		var theta: float = float(step) * TAU / 24.0
		base_ring.append(foot_center + Vector2(cos(theta) * 19.0, sin(theta) * 8.5))
	draw_polyline(base_ring, Color(0.45, 0.82, 1.0, 0.36), 1.6, true)
	for seg in range(2):
		var base_a: float = now * 4.4 + float(seg) * PI
		var arc_pts: PackedVector2Array = PackedVector2Array()
		for step in range(8):
			var theta: float = base_a + float(step) * (1.15 / 7.0)
			arc_pts.append(foot_center + Vector2(cos(theta) * 22.0, sin(theta) * 9.8))
		draw_polyline(arc_pts, Color(0.66, 0.56, 1.0, 0.68), 2.0, true)
	var vel: Vector2 = game.player.move_velocity
	if vel.length_squared() > 256.0:
		var move_dir: Vector2 = vel.normalized()
		var side: Vector2 = Vector2(-move_dir.y, move_dir.x)
		var waist: Vector2 = player_at + Vector2(0.0, -24.0)
		for i in range(3):
			var step_phase: float = fmod(now * 3.5 + float(i) * 0.33, 1.0)
			var dist: float = 16.0 + float(i) * 10.0 + step_phase * 6.0
			var tip: Vector2 = waist - move_dir * dist
			var wing_back: Vector2 = tip - move_dir * 8.0
			var col: Color = Color(0.52, 0.84, 1.0, (0.68 - 0.16 * float(i)) * (1.0 - 0.3 * step_phase))
			draw_polyline(PackedVector2Array([wing_back + side * 8.0, tip, wing_back - side * 8.0]), col, 2.0, true)
