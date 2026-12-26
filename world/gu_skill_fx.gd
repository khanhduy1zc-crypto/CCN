extends Node2D
class_name GuSkillFx025

const DURATIONS: Dictionary = {
	"moon_muzzle": 0.24,
	"moon_impact": 0.34,
	"fire_muzzle": 0.24,
	"fire_impact": 0.40,
	"moon_trail": 0.21,
	"fire_trail": 0.21,
	"strength_burst": 0.44,
	"jade_activate": 0.42,
	"jade_shatter": 0.38,
	"heal_bloom": 0.56,
	"speed_burst": 0.38,
	"speed_afterimage": 0.27,
	"scout_pulse": 0.63,
	"sword_launch": 0.46,
	"wing_launch": 0.46,
	"flight_trail": 0.29
}

var kind: String = "moon_muzzle"
var direction: Vector2 = Vector2.RIGHT
var age: float = 0.0
var duration: float = 0.25
var motes: Array[Dictionary] = []

# Shared additive material: skill light adds over the bright daytime ground
# instead of sitting on it as flat paint (same trick as the lantern glow).
static var _additive_material: CanvasItemMaterial = null

static func _glow_material() -> CanvasItemMaterial:
	if _additive_material == null:
		_additive_material = CanvasItemMaterial.new()
		_additive_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _additive_material

static func spawn(parent: Node, at: Vector2, fx_kind: String, dir: Vector2 = Vector2.RIGHT) -> GuSkillFx025:
	if parent == null:
		return null
	var fx: GuSkillFx025 = new()
	parent.add_child(fx)
	fx.configure(at, fx_kind, dir)
	return fx

func _init() -> void:
	z_index = 4
	material = _glow_material()

func configure(at: Vector2, fx_kind: String, dir: Vector2 = Vector2.RIGHT) -> void:
	z_index = 4
	position = at
	kind = fx_kind
	direction = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	age = 0.0
	duration = float(DURATIONS.get(fx_kind, 0.25))
	_seed_motes()
	queue_redraw()

func _process(delta: float) -> void:
	age += delta
	if age >= duration:
		queue_free()
		return
	queue_redraw()

func _seed_motes() -> void:
	motes.clear()
	var base_angle: float = direction.angle()
	match kind:
		"moon_muzzle":
			for i in range(6):
				var spread: float = lerpf(-0.75, 0.75, float(i) / 5.0) + randf_range(-0.12, 0.12)
				motes.append({
					"shape": "circle",
					"origin": Vector2.from_angle(base_angle + spread) * randf_range(4.0, 9.0),
					"vel": Vector2.from_angle(base_angle + spread) * randf_range(55.0, 95.0),
					"size": randf_range(2.7, 4.5),
					"color": Color(0.76, 0.99, 1.0) if i % 2 == 0 else Color(0.42, 0.88, 0.98)
				})
		"moon_impact":
			for i in range(9):
				var angle: float = base_angle + PI + float(i) * (TAU / 9.0) + randf_range(-0.18, 0.18)
				motes.append({
					"shape": "shard",
					"origin": Vector2.from_angle(angle) * 5.0,
					"vel": Vector2.from_angle(angle) * randf_range(65.0, 115.0),
					"size": randf_range(8.0, 13.0),
					"rot": angle,
					"spin": randf_range(-4.0, 4.0),
					"color": Color(0.84, 0.99, 1.0) if i % 2 == 0 else Color(0.45, 0.88, 0.98)
				})
		"fire_muzzle":
			for i in range(5):
				var spread: float = randf_range(-0.55, 0.55)
				motes.append({
					"shape": "circle",
					"origin": Vector2.from_angle(base_angle + spread) * 6.0,
					"vel": Vector2.from_angle(base_angle + spread) * randf_range(60.0, 105.0),
					"size": randf_range(2.7, 4.2),
					"color": Color(1.0, 0.88, 0.40)
				})
		"fire_impact":
			for i in range(12):
				var angle: float = float(i) * (TAU / 12.0) + randf_range(-0.22, 0.22)
				motes.append({
					"shape": "circle",
					"origin": Vector2.from_angle(angle) * randf_range(3.0, 8.0),
					"vel": Vector2.from_angle(angle) * randf_range(42.0, 92.0) + Vector2(0.0, -34.0),
					"size": randf_range(3.0, 5.4),
					"color": Color(1.0, 0.78, 0.25) if i % 2 == 0 else Color(0.96, 0.34, 0.12)
				})
		"strength_burst":
			for i in range(12):
				var x_off: float = lerpf(-28.0, 28.0, float(i) / 11.0) + randf_range(-3.0, 3.0)
				motes.append({
					"shape": "streak",
					"origin": Vector2(x_off, randf_range(-10.0, 4.0)),
					"vel": Vector2(x_off * 0.35, randf_range(-125.0, -75.0)),
					"size": randf_range(16.0, 26.0),
					"rot": -PI * 0.5,
					"color": Color(1.0, 0.80, 0.28) if i % 2 == 0 else Color(0.92, 0.52, 0.14)
				})
		"jade_shatter":
			for i in range(12):
				var angle: float = float(i) * (TAU / 12.0) + randf_range(-0.15, 0.15)
				motes.append({
					"shape": "shard",
					"origin": Vector2.from_angle(angle) * randf_range(8.0, 14.0) + Vector2(0.0, -24.0),
					"vel": Vector2.from_angle(angle) * randf_range(68.0, 120.0),
					"size": randf_range(8.5, 14.0),
					"rot": angle,
					"spin": randf_range(-6.0, 6.0),
					"color": Color(0.55, 0.99, 0.78) if i % 2 == 0 else Color(0.28, 0.86, 0.60)
				})
		"heal_bloom":
			for i in range(12):
				var angle: float = float(i) * (TAU / 12.0)
				motes.append({
					"shape": "petal",
					"origin": Vector2(cos(angle) * randf_range(8.0, 22.0), sin(angle) * 6.0 - 6.0),
					"vel": Vector2(cos(angle) * 14.0, randf_range(-78.0, -48.0)),
					"size": randf_range(8.5, 12.5),
					"rot": randf_range(-0.6, 0.6),
					"phase": randf_range(0.0, TAU),
					"color": Color(0.45, 0.96, 0.62) if i % 2 == 0 else Color(0.96, 0.88, 0.42)
				})
		"speed_burst":
			for i in range(10):
				var lateral: float = lerpf(-18.0, 18.0, float(i) / 9.0)
				var side: Vector2 = Vector2(-direction.y, direction.x)
				motes.append({
					"shape": "streak",
					"origin": side * lateral + Vector2(0.0, -18.0),
					"vel": -direction * randf_range(95.0, 155.0),
					"size": randf_range(19.0, 32.0),
					"rot": base_angle,
					"color": Color(0.52, 0.84, 1.0) if i % 2 == 0 else Color(0.68, 0.56, 0.98)
				})
		"sword_launch":
			for i in range(6):
				var angle: float = float(i) * (TAU / 6.0) + 0.4
				motes.append({
					"shape": "shard",
					"origin": Vector2(cos(angle) * 14.0, sin(angle) * 6.0 - 12.0),
					"vel": Vector2(cos(angle) * 26.0, randf_range(-95.0, -60.0)),
					"size": randf_range(7.5, 11.5),
					"rot": -PI * 0.5,
					"spin": 0.0,
					"color": Color(0.76, 0.96, 1.0)
				})
		"wing_launch":
			for i in range(9):
				var angle: float = float(i) * (TAU / 9.0) + randf_range(-0.2, 0.2)
				motes.append({
					"shape": "feather",
					"origin": Vector2(cos(angle) * 10.0, sin(angle) * 6.0 - 16.0),
					"vel": Vector2(cos(angle) * randf_range(44.0, 74.0), randf_range(-42.0, 12.0)),
					"size": randf_range(6.0, 9.0),
					"rot": angle,
					"phase": randf_range(0.0, TAU),
					"color": Color(0.95, 0.96, 0.90) if i % 2 == 0 else Color(0.76, 0.90, 0.94)
				})
		"flight_trail":
			for i in range(3):
				var side: Vector2 = Vector2(-direction.y, direction.x)
				motes.append({
					"shape": "circle",
					"origin": side * (-4.0 if i == 0 else (4.0 if i == 1 else 0.0)),
					"vel": -direction * randf_range(24.0, 42.0) + Vector2(0.0, -8.0),
					"size": randf_range(2.4, 3.8),
					"color": Color(0.84, 0.96, 0.98)
				})

func _draw() -> void:
	var t: float = clampf(age / maxf(duration, 0.001), 0.0, 1.0)
	var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
	var fade: float = 1.0 - t * t
	match kind:
		"moon_muzzle":
			_draw_moon_muzzle(t, ease_out, fade)
		"moon_impact":
			_draw_moon_impact(t, ease_out, fade)
		"fire_muzzle":
			_draw_fire_muzzle(t, ease_out, fade)
		"fire_impact":
			_draw_fire_impact(t, ease_out, fade)
		"moon_trail":
			_draw_moon_trail(t, fade)
		"fire_trail":
			_draw_fire_trail(t, fade)
		"strength_burst":
			_draw_strength_burst(ease_out, fade)
		"jade_activate":
			_draw_jade_activate(t, ease_out, fade)
		"jade_shatter":
			_draw_jade_shatter(ease_out, fade)
		"heal_bloom":
			_draw_heal_bloom(t, ease_out, fade)
		"speed_burst":
			_draw_speed_burst(ease_out, fade)
		"speed_afterimage":
			_draw_speed_afterimage(t, fade)
		"scout_pulse":
			_draw_scout_pulse(t, ease_out, fade)
		"sword_launch":
			_draw_sword_launch(t, ease_out, fade)
		"wing_launch":
			_draw_wing_launch(t, ease_out, fade)
		"flight_trail":
			_draw_flight_trail(t, fade)
	_draw_seeded_motes(t, fade)

func _draw_moon_muzzle(t: float, ease_out: float, fade: float) -> void:
	_draw_glow(direction * 6.0, lerpf(16.0, 30.0, ease_out), Color(0.40, 0.85, 0.95), fade)
	var angle: float = direction.angle()
	var center: Vector2 = direction * (4.0 + 10.0 * ease_out)
	_draw_crescent(center, 12.0 + 10.0 * ease_out, angle, 1.15, Color(0.45, 0.92, 0.99, fade * 0.85), Color(0.95, 1.0, 1.0, fade * 0.95), 4.0 * (1.0 - 0.5 * t))
	draw_circle(direction * 3.0, 5.5 * (1.0 - t), Color(0.85, 0.99, 1.0, fade * 0.7))

func _draw_moon_impact(t: float, ease_out: float, fade: float) -> void:
	_draw_glow(Vector2.ZERO, lerpf(20.0, 48.0, ease_out), Color(0.38, 0.82, 0.95), fade)
	_draw_ground_ring(14.0, lerpf(14.0, 48.0, ease_out), Color(0.45, 0.90, 0.98), fade)
	var ring_r: float = lerpf(8.0, 42.0, ease_out)
	draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 26, Color(0.50, 0.93, 0.99, fade * 0.85), 3.2 * (1.0 - 0.6 * t), true)
	draw_arc(Vector2.ZERO, ring_r * 0.72, 0.0, TAU, 20, Color(0.94, 1.0, 1.0, fade * 0.90), 1.8, true)
	_draw_crescent(Vector2.ZERO, lerpf(10.0, 26.0, ease_out), direction.angle() + PI, 1.3, Color(0.62, 0.96, 1.0, fade * 0.85), Color(1.0, 1.0, 1.0, fade), 3.5)

func _draw_fire_muzzle(t: float, ease_out: float, fade: float) -> void:
	_draw_glow(direction * 8.0, lerpf(16.0, 30.0, ease_out), Color(0.95, 0.45, 0.12), fade)
	var angle: float = direction.angle()
	var reach: float = lerpf(18.0, 30.0, ease_out)
	var flare: float = 1.0 - 0.35 * t
	_draw_flame_cone(angle, reach, 10.0 * flare, Color(0.90, 0.22, 0.08, fade * 0.88))
	_draw_flame_cone(angle, reach * 0.76, 6.5 * flare, Color(1.0, 0.62, 0.14, fade * 0.95))
	_draw_flame_cone(angle, reach * 0.48, 3.4 * flare, Color(1.0, 0.95, 0.58, fade))

func _draw_fire_impact(t: float, ease_out: float, fade: float) -> void:
	_draw_glow(Vector2.ZERO, lerpf(22.0, 52.0, ease_out), Color(0.95, 0.42, 0.10), fade)
	_draw_ground_ring(14.0, lerpf(14.0, 48.0, ease_out), Color(1.0, 0.55, 0.14), fade)
	var radius: float = lerpf(10.0, 40.0, ease_out)
	draw_circle(Vector2.ZERO, radius * 0.55, Color(0.95, 0.28, 0.08, fade * 0.42))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 26, Color(1.0, 0.58, 0.14, fade * 0.85), 3.5 * (1.0 - 0.55 * t), true)
	var burst_r: float = lerpf(8.0, 25.0, ease_out)
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(12):
		var a: float = float(i) * (TAU / 12.0)
		var r: float = burst_r if i % 2 == 0 else burst_r * 0.52
		pts.append(Vector2.from_angle(a) * r)
	draw_colored_polygon(pts, Color(1.0, 0.66, 0.18, fade * 0.80))
	draw_circle(Vector2.ZERO, burst_r * 0.35, Color(1.0, 0.94, 0.55, fade * 0.95))

func _draw_moon_trail(t: float, fade: float) -> void:
	_draw_glow(Vector2.ZERO, 14.0 * (1.0 - 0.4 * t), Color(0.40, 0.85, 0.95), fade * 0.8)
	var drift: Vector2 = -direction * (8.0 * t)
	_draw_crescent(drift, 8.0 - 2.5 * t, direction.angle(), 0.95, Color(0.45, 0.90, 0.98, fade * 0.62), Color(0.92, 1.0, 1.0, fade * 0.75), 2.2)

func _draw_fire_trail(t: float, fade: float) -> void:
	_draw_glow(Vector2.ZERO, 13.0 * (1.0 - 0.4 * t), Color(0.95, 0.45, 0.12), fade * 0.8)
	var drift: Vector2 = Vector2(0.0, -14.0 * t) - direction * (6.0 * t)
	var r: float = 4.6 * (1.0 - 0.45 * t)
	draw_circle(drift, r, Color(0.96, 0.35, 0.10, fade * 0.65))
	draw_circle(drift, r * 0.55, Color(1.0, 0.82, 0.30, fade * 0.85))

func _draw_strength_burst(ease_out: float, fade: float) -> void:
	_draw_glow(Vector2(0.0, -18.0), lerpf(22.0, 52.0, ease_out), Color(0.92, 0.55, 0.16), fade)
	_draw_ground_ring(20.0, lerpf(16.0, 54.0, ease_out), Color(1.0, 0.72, 0.24), fade)
	var r_outer: float = lerpf(12.0, 56.0, ease_out)
	var r_inner: float = lerpf(8.0, 40.0, ease_out)
	_draw_ellipse_ring(Vector2(0.0, -6.0), r_outer, r_outer * 0.48, Color(0.88, 0.46, 0.12, fade * 0.85), 4.0)
	_draw_ellipse_ring(Vector2(0.0, -6.0), r_inner, r_inner * 0.48, Color(1.0, 0.80, 0.26, fade * 0.92), 2.5)
	draw_arc(Vector2(0.0, -24.0), lerpf(14.0, 42.0, ease_out), -PI * 0.85, -PI * 0.15, 16, Color(1.0, 0.76, 0.24, fade * 0.70), 3.0, true)

func _draw_jade_activate(t: float, ease_out: float, fade: float) -> void:
	var center: Vector2 = Vector2(0.0, -26.0)
	var hex_r: float = lerpf(14.0, 40.0, ease_out)
	var rot: float = lerpf(0.0, 0.35, ease_out)
	var fill_pts: PackedVector2Array = PackedVector2Array()
	for i in range(6):
		fill_pts.append(center + Vector2.from_angle(rot + float(i) * (TAU / 6.0)) * hex_r)
	_draw_glow(center, lerpf(24.0, 54.0, ease_out), Color(0.32, 0.90, 0.62), fade)
	_draw_ground_ring(20.0, lerpf(16.0, 50.0, ease_out), Color(0.42, 0.96, 0.70), fade)
	draw_colored_polygon(fill_pts, Color(0.35, 0.94, 0.72, fade * 0.18))
	_draw_polygon_ring(center, hex_r, 6, rot, Color(0.46, 0.99, 0.76, fade * 0.90), 2.6)
	draw_arc(center, lerpf(10.0, 32.0, ease_out), 0.0, TAU, 28, Color(0.82, 1.0, 0.92, fade * 0.65), 1.6, true)
	for pt in fill_pts:
		draw_circle(pt, 2.4 * (1.0 - 0.5 * t), Color(0.86, 1.0, 0.94, fade * 0.88))

func _draw_jade_shatter(ease_out: float, fade: float) -> void:
	var center: Vector2 = Vector2(0.0, -24.0)
	_draw_polygon_ring(center, lerpf(18.0, 44.0, ease_out), 6, 0.25, Color(0.46, 0.96, 0.74, fade * 0.65), 2.2)

func _draw_heal_bloom(t: float, ease_out: float, fade: float) -> void:
	_draw_glow(Vector2(0.0, -14.0), lerpf(24.0, 54.0, ease_out), Color(0.36, 0.92, 0.52), fade)
	_draw_ground_ring(4.0, lerpf(16.0, 52.0, ease_out), Color(0.42, 0.96, 0.58), fade)
	var r1: float = lerpf(10.0, 46.0, ease_out)
	var t2: float = clampf((t - 0.14) / 0.86, 0.0, 1.0)
	var r2: float = lerpf(8.0, 38.0, 1.0 - (1.0 - t2) * (1.0 - t2))
	_draw_ellipse_ring(Vector2(0.0, -8.0), r1, r1 * 0.45, Color(0.38, 0.95, 0.62, fade * 0.85), 2.5)
	if t2 > 0.0:
		_draw_ellipse_ring(Vector2(0.0, -14.0), r2, r2 * 0.45, Color(0.96, 0.86, 0.40, (1.0 - t2) * 0.80), 2.0)

func _draw_speed_burst(ease_out: float, fade: float) -> void:
	_draw_glow(Vector2(0.0, -16.0), lerpf(22.0, 50.0, ease_out), Color(0.42, 0.72, 0.98), fade)
	_draw_ground_ring(20.0, lerpf(16.0, 52.0, ease_out), Color(0.50, 0.84, 1.0), fade)
	var rx: float = lerpf(14.0, 48.0, ease_out)
	_draw_ellipse_ring(Vector2(0.0, -6.0), rx, rx * 0.44, Color(0.45, 0.80, 1.0, fade * 0.86), 2.6)
	_draw_ellipse_ring(Vector2(0.0, -14.0), rx * 0.75, rx * 0.34, Color(0.68, 0.52, 0.98, fade * 0.72), 2.0)

func _draw_speed_afterimage(t: float, fade: float) -> void:
	var body: PackedVector2Array = PackedVector2Array([
		Vector2(-8, -48), Vector2(-13, -41), Vector2(-12, -20),
		Vector2(-8, -9), Vector2(8, -9), Vector2(12, -20),
		Vector2(13, -41), Vector2(8, -48)
	])
	draw_colored_polygon(body, Color(0.42, 0.78, 0.98, fade * 0.34))
	draw_polyline(body, Color(0.66, 0.62, 1.0, fade * 0.58), 1.6, true)
	_draw_ellipse_ring(Vector2(0.0, -6.0), lerpf(14.0, 26.0, t), lerpf(6.0, 11.0, t), Color(0.50, 0.84, 1.0, fade * 0.55), 1.6)

func _draw_scout_pulse(t: float, ease_out: float, fade: float) -> void:
	var center: Vector2 = Vector2(0.0, -12.0)
	var outer_r: float = lerpf(16.0, 190.0, ease_out)
	draw_arc(center, outer_r, 0.0, TAU, 56, Color(0.36, 0.96, 0.64, fade * 0.82), 2.6 * (1.0 - 0.4 * t), true)
	var t2: float = clampf((t - 0.12) / 0.88, 0.0, 1.0)
	if t2 > 0.0:
		var inner_r: float = lerpf(12.0, 148.0, 1.0 - (1.0 - t2) * (1.0 - t2))
		draw_arc(center, inner_r, 0.0, TAU, 48, Color(0.64, 0.99, 0.78, (1.0 - t2) * 0.52), 1.6, true)
	for i in range(4):
		var a: float = t * 1.6 + float(i) * (TAU * 0.25)
		draw_arc(center, outer_r - 5.0, a - 0.14, a + 0.14, 8, Color(0.84, 1.0, 0.90, fade * 0.85), 2.2, true)

func _draw_sword_launch(t: float, ease_out: float, fade: float) -> void:
	_draw_glow(Vector2(0.0, -20.0), lerpf(22.0, 52.0, ease_out), Color(0.55, 0.88, 0.98), fade)
	_draw_ground_ring(20.0, lerpf(16.0, 54.0, ease_out), Color(0.68, 0.95, 1.0), fade)
	var rx: float = lerpf(12.0, 46.0, ease_out)
	_draw_ellipse_ring(Vector2(0.0, -8.0), rx, rx * 0.42, Color(0.68, 0.95, 1.0, fade * 0.88), 2.6)
	var blade_h: float = lerpf(28.0, 72.0, ease_out)
	var blade_w: float = 7.0 * (1.0 - 0.55 * t)
	var base_y: float = -6.0 - 18.0 * ease_out
	_draw_diamond(Vector2(0.0, base_y - blade_h * 0.45), blade_h * 0.55, blade_w, -PI * 0.5, Color(0.74, 0.96, 1.0, fade * 0.88))
	_draw_diamond(Vector2(0.0, base_y - blade_h * 0.45), blade_h * 0.40, blade_w * 0.48, -PI * 0.5, Color(0.96, 1.0, 1.0, fade * 0.95))

func _draw_wing_launch(t: float, ease_out: float, fade: float) -> void:
	_draw_glow(Vector2(0.0, -18.0), lerpf(24.0, 54.0, ease_out), Color(0.80, 0.90, 0.92), fade)
	_draw_ground_ring(20.0, lerpf(16.0, 56.0, ease_out), Color(0.90, 0.95, 0.92), fade)
	var r1: float = lerpf(14.0, 52.0, ease_out)
	var r2: float = lerpf(10.0, 38.0, ease_out)
	_draw_ellipse_ring(Vector2(0.0, -10.0), r1, r1 * 0.44, Color(0.92, 0.94, 0.88, fade * 0.84), 2.4)
	_draw_ellipse_ring(Vector2(0.0, -22.0), r2, r2 * 0.42, Color(0.76, 0.92, 0.95, fade * 0.72), 1.8 * (1.0 - 0.4 * t))

func _draw_flight_trail(t: float, fade: float) -> void:
	var side: Vector2 = Vector2(-direction.y, direction.x)
	var p0: Vector2 = -direction * (4.0 + 10.0 * t)
	var p1: Vector2 = p0 - direction * 18.0 + side * sin(t * PI) * 4.0
	draw_line(p0, p1, Color(0.84, 0.95, 0.96, fade * 0.55), 2.0 * (1.0 - 0.5 * t), true)

func _draw_seeded_motes(t: float, fade: float) -> void:
	for mote in motes:
		var pos: Vector2 = mote["origin"] + mote["vel"] * age
		var col: Color = mote["color"]
		var draw_col: Color = Color(col.r, col.g, col.b, col.a * fade)
		var size: float = float(mote["size"])
		match str(mote["shape"]):
			"circle":
				draw_circle(pos, maxf(0.6, size * (1.0 - 0.4 * t)), draw_col)
			"shard":
				var rot: float = float(mote["rot"]) + float(mote.get("spin", 0.0)) * age
				_draw_diamond(pos, size * (1.0 - 0.3 * t), size * 0.36, rot, draw_col)
			"petal":
				var sway: float = sin(t * 9.0 + float(mote.get("phase", 0.0))) * 5.0
				var rot: float = float(mote["rot"]) + sway * 0.08
				_draw_diamond(pos + Vector2(sway, 0.0), size, size * 0.46, rot, draw_col)
			"feather":
				var rock: float = sin(t * 11.0 + float(mote.get("phase", 0.0))) * 0.35
				_draw_diamond(pos + Vector2(0.0, sin(t * 7.0) * 3.0), size, size * 0.32, float(mote["rot"]) + rock, draw_col)
			"streak":
				var rot: float = float(mote["rot"])
				var end_pt: Vector2 = pos + Vector2.from_angle(rot) * size * (1.0 - 0.35 * t)
				draw_line(pos, end_pt, draw_col, 2.2 * (1.0 - 0.4 * t), true)

# Layered additive halo (lantern-style): three soft ellipse fills, low alpha
# each, so the core shape keeps its colour instead of blowing out to white.
func _draw_glow(center: Vector2, rx: float, color: Color, fade: float) -> void:
	for ring in [[1.0, 0.10], [0.66, 0.14], [0.38, 0.20]]:
		var r: float = rx * float(ring[0])
		_draw_ellipse_fill(center, r, r * 0.72, Color(color.r, color.g, color.b, float(ring[1]) * fade))

# Flat ellipse ring on the ground plane under the burst: anchors the effect
# to the floor at gameplay camera scale. ground_y is relative to the spawn
# point (launch/burst fx spawn 24px above the feet, impacts at hit height).
func _draw_ground_ring(ground_y: float, rx: float, color: Color, fade: float) -> void:
	var center: Vector2 = Vector2(0.0, ground_y)
	_draw_ellipse_fill(center, rx, rx * 0.42, Color(color.r, color.g, color.b, 0.10 * fade))
	_draw_ellipse_ring(center, rx, rx * 0.42, Color(color.r, color.g, color.b, 0.75 * fade), 3.0)
	_draw_ellipse_ring(center, rx * 0.72, rx * 0.30, Color(1.0, 1.0, 1.0, 0.45 * fade), 1.6)

func _draw_ellipse_fill(center: Vector2, rx: float, ry: float, color: Color, segments: int = 24) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(segments):
		var a: float = float(i) * TAU / float(segments)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)

func _draw_ellipse_ring(center: Vector2, rx: float, ry: float, color: Color, width: float, segments: int = 28) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(segments + 1):
		var a: float = float(i) * TAU / float(segments)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, color, width, true)

func _draw_polygon_ring(center: Vector2, radius: float, sides: int, rot: float, color: Color, width: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(sides + 1):
		var a: float = rot + float(i) * TAU / float(sides)
		pts.append(center + Vector2.from_angle(a) * radius)
	draw_polyline(pts, color, width, true)

func _draw_diamond(center: Vector2, half_len: float, half_w: float, angle: float, color: Color) -> void:
	var fwd: Vector2 = Vector2.from_angle(angle)
	var side: Vector2 = Vector2(-fwd.y, fwd.x)
	var pts: PackedVector2Array = PackedVector2Array([
		center + fwd * half_len,
		center + side * half_w,
		center - fwd * half_len,
		center - side * half_w
	])
	draw_colored_polygon(pts, color)

func _draw_crescent(center: Vector2, radius: float, angle: float, span: float, outer_color: Color, core_color: Color, width: float) -> void:
	draw_arc(center, radius, angle - span, angle + span, 14, outer_color, width, true)
	draw_arc(center, radius * 0.82, angle - span * 0.72, angle + span * 0.72, 12, core_color, maxf(1.2, width * 0.55), true)

func _draw_flame_cone(angle: float, reach: float, half_w: float, color: Color) -> void:
	var fwd: Vector2 = Vector2.from_angle(angle)
	var side: Vector2 = Vector2(-fwd.y, fwd.x)
	var pts: PackedVector2Array = PackedVector2Array([
		fwd * reach,
		fwd * (reach * 0.25) + side * half_w,
		-fwd * (reach * 0.16),
		fwd * (reach * 0.25) - side * half_w
	])
	draw_colored_polygon(pts, color)
