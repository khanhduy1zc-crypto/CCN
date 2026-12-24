extends Node2D
class_name GuSkillFx025

# Smooth 3D-render-look Gu skill VFX for the isometric 2D game (no pixel
# art, no flat geometry): soft multi-step radial gradients, fake bloom with
# a faint chromatic fringe, feathered light ribbons, a shimmering ground /
# water reflection under the core and a front haze pass. Every effect is
# still ONE node (budget unchanged) and draws a depth stack: contact shadow
# + light pool + reflection -> back orbiters (dim, desaturated, higher) ->
# gradient light column -> bloom -> volumetric core -> front orbiters
# (bright, larger, lower) -> debris/sparkles -> haze. Gradient quality
# scales down automatically when many effects are alive, so the soft look
# never costs the frame budget in a crowded fight.

const DURATIONS: Dictionary = {
	"moon_muzzle": 0.22,
	"moon_impact": 0.36,
	"fire_muzzle": 0.22,
	"fire_impact": 0.42,
	"moon_trail": 0.18,
	"fire_trail": 0.18,
	"strength_burst": 0.50,
	"jade_activate": 0.52,
	"jade_shatter": 0.40,
	"heal_bloom": 0.70,
	"speed_burst": 0.44,
	"speed_afterimage": 0.26,
	"scout_pulse": 0.78,
	"sword_launch": 0.56,
	"wing_launch": 0.56,
	"flight_trail": 0.26
}

const MAX_MOTES: int = 12
# Concentric steps for soft radial gradients at full quality; _soft_steps()
# lowers this under load instead of dropping whole effects.
const SOFT_GRADIENT_STEPS: int = 10
# Effects are tuned to read at the real 1280x720 game camera, not just in
# zoomed previews: overall scale, orbiter/mote size and sparkle density are
# boosted while the node/mote/live caps stay unchanged.
const FX_SCALE: float = 1.35
const BLOOM_ALPHA_CAP: float = 0.20
const REFLECTION_ALPHA_CAP: float = 0.22
const MAX_LIVE_FX: int = 72
const TRAIL_KINDS: Array = ["moon_trail", "fire_trail", "flight_trail", "speed_afterimage"]
const ECHO_KINDS: Array = [
	"moon_impact", "fire_impact", "strength_burst", "jade_activate",
	"jade_shatter", "heal_bloom", "speed_burst", "sword_launch", "wing_launch"
]
# Per-kind light language. lift = core height above the ground ellipse,
# beam = light-column height (0 = none), orbit/orbits = circling shards,
# orbs, petals... that give the effect its volume.
const STYLES: Dictionary = {
	"moon_muzzle": {"glow": Color(0.30, 0.82, 1.0), "accent": Color(0.90, 1.0, 1.0), "glow_radius": 27.0, "center": Vector2(8, -4), "ellipse": false, "lift": 10.0, "beam": 0.0, "orbit": "orb", "orbits": 3},
	"moon_impact": {"glow": Color(0.30, 0.82, 1.0), "accent": Color(0.90, 1.0, 1.0), "glow_radius": 38.0, "center": Vector2(0, -6), "ellipse": true, "lift": 16.0, "beam": 34.0, "orbit": "shard", "orbits": 6},
	"moon_trail": {"glow": Color(0.30, 0.82, 1.0), "accent": Color(0.90, 1.0, 1.0), "glow_radius": 15.0, "center": Vector2(0, 0), "ellipse": false, "lift": 4.0, "beam": 0.0, "orbit": "orb", "orbits": 2},
	"fire_muzzle": {"glow": Color(1.0, 0.42, 0.08), "accent": Color(1.0, 0.88, 0.40), "glow_radius": 27.0, "center": Vector2(8, -4), "ellipse": false, "lift": 10.0, "beam": 0.0, "orbit": "ember", "orbits": 3},
	"fire_impact": {"glow": Color(1.0, 0.40, 0.06), "accent": Color(1.0, 0.82, 0.30), "glow_radius": 40.0, "center": Vector2(0, -6), "ellipse": true, "lift": 18.0, "beam": 40.0, "orbit": "ember", "orbits": 7},
	"fire_trail": {"glow": Color(1.0, 0.42, 0.08), "accent": Color(1.0, 0.88, 0.40), "glow_radius": 14.0, "center": Vector2(0, 0), "ellipse": false, "lift": 5.0, "beam": 0.0, "orbit": "ember", "orbits": 2},
	"strength_burst": {"glow": Color(1.0, 0.60, 0.12), "accent": Color(1.0, 0.88, 0.38), "glow_radius": 48.0, "center": Vector2(0, -18), "ellipse": true, "lift": 26.0, "beam": 56.0, "orbit": "shard", "orbits": 7},
	"jade_activate": {"glow": Color(0.26, 0.95, 0.66), "accent": Color(0.84, 1.0, 0.92), "glow_radius": 44.0, "center": Vector2(0, -26), "ellipse": true, "lift": 34.0, "beam": 84.0, "orbit": "shard", "orbits": 6},
	"jade_shatter": {"glow": Color(0.26, 0.95, 0.66), "accent": Color(0.84, 1.0, 0.92), "glow_radius": 42.0, "center": Vector2(0, -24), "ellipse": true, "lift": 30.0, "beam": 0.0, "orbit": "shard", "orbits": 8},
	"heal_bloom": {"glow": Color(0.32, 0.96, 0.54), "accent": Color(0.98, 0.90, 0.46), "glow_radius": 46.0, "center": Vector2(0, -16), "ellipse": true, "lift": 30.0, "beam": 88.0, "orbit": "petal", "orbits": 8},
	"speed_burst": {"glow": Color(0.40, 0.74, 1.0), "accent": Color(0.74, 0.56, 1.0), "glow_radius": 46.0, "center": Vector2(0, -16), "ellipse": true, "lift": 24.0, "beam": 0.0, "orbit": "orb", "orbits": 6},
	"speed_afterimage": {"glow": Color(0.40, 0.74, 1.0), "accent": Color(0.74, 0.56, 1.0), "glow_radius": 32.0, "center": Vector2(0, -26), "ellipse": true, "lift": 20.0, "beam": 0.0, "orbit": "orb", "orbits": 3},
	"scout_pulse": {"glow": Color(0.28, 0.97, 0.58), "accent": Color(0.82, 1.0, 0.88), "glow_radius": 50.0, "center": Vector2(0, -12), "ellipse": true, "lift": 22.0, "beam": 64.0, "orbit": "orb", "orbits": 5},
	"sword_launch": {"glow": Color(0.52, 0.90, 1.0), "accent": Color(0.96, 1.0, 1.0), "glow_radius": 46.0, "center": Vector2(0, -24), "ellipse": true, "lift": 38.0, "beam": 96.0, "orbit": "rune", "orbits": 6},
	"wing_launch": {"glow": Color(0.94, 0.90, 0.76), "accent": Color(0.78, 0.93, 0.97), "glow_radius": 48.0, "center": Vector2(0, -20), "ellipse": true, "lift": 32.0, "beam": 72.0, "orbit": "feather", "orbits": 7},
	"flight_trail": {"glow": Color(0.78, 0.92, 0.96), "accent": Color(1.0, 1.0, 1.0), "glow_radius": 16.0, "center": Vector2(0, 0), "ellipse": false, "lift": 4.0, "beam": 0.0, "orbit": "orb", "orbits": 2}
}
const EXTRA_LAYERS: Dictionary = {
	"moon_muzzle": "volumetric_crescent", "moon_impact": "shockwave_shards",
	"moon_trail": "tapered_ribbon", "fire_muzzle": "volumetric_flame",
	"fire_impact": "fireball_debris", "fire_trail": "rising_embers",
	"strength_burst": "ground_cracks_pillars", "jade_activate": "extruded_hex_prism",
	"jade_shatter": "prism_shards", "heal_bloom": "helix_petals",
	"speed_burst": "wind_ribbons", "speed_afterimage": "ghost_echoes",
	"scout_pulse": "perspective_radar", "sword_launch": "extruded_blade_runes",
	"wing_launch": "layered_feather_wings", "flight_trail": "twin_ribbons"
}
const DEPTH_LAYERS: Array = [
	"depth_shadow", "ground_ellipse", "ground_reflection", "volumetric_beam",
	"soft_bloom", "orbiters_back", "orbiters_front", "shockwave",
	"curved_light_ribbons", "atmospheric_haze"
]

static var _live_count: int = 0

var kind: String = "moon_muzzle"
var direction: Vector2 = Vector2.RIGHT
var age: float = 0.0
var duration: float = 0.25
var motes: Array[Dictionary] = []
var layer_names: Array[String] = []
var glow_color: Color = Color.WHITE
var accent_color: Color = Color.WHITE
var glow_radius: float = 20.0
var _seed: float = 0.0

static func live_count() -> int:
	return _live_count

# Attack/decay rhythm shared by glow and sparkles: fast bloom, soft tail.
static func envelope_at(t: float) -> float:
	var clamped: float = clampf(t, 0.0, 1.0)
	var attack: float = clampf(clamped / 0.16, 0.0, 1.0)
	var smooth_attack: float = attack * attack * (3.0 - 2.0 * attack)
	return smooth_attack * pow(1.0 - clamped, 0.65)

static func spawn(parent: Node, at: Vector2, fx_kind: String, dir: Vector2 = Vector2.RIGHT) -> GuSkillFx025:
	if parent == null:
		return null
	# Trails are emitted every few frames; under heavy load they are the
	# first thing dropped so one-shot skill flashes always stay readable.
	if _live_count >= MAX_LIVE_FX and TRAIL_KINDS.has(fx_kind):
		return null
	var fx: GuSkillFx025 = new()
	parent.add_child(fx)
	fx.configure(at, fx_kind, dir)
	return fx

func _init() -> void:
	z_index = 4

func _enter_tree() -> void:
	_live_count += 1

func _exit_tree() -> void:
	_live_count = maxi(0, _live_count - 1)

func configure(at: Vector2, fx_kind: String, dir: Vector2 = Vector2.RIGHT) -> void:
	z_index = 4
	position = at
	kind = fx_kind
	direction = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	age = 0.0
	duration = float(DURATIONS.get(fx_kind, 0.25))
	var style: Dictionary = STYLES.get(fx_kind, STYLES["moon_muzzle"])
	glow_color = style["glow"]
	accent_color = style["accent"]
	glow_radius = float(style["glow_radius"]) * FX_SCALE
	_seed = randf_range(0.0, TAU)
	layer_names = ["glow_halo", "light_pool", "core", "motes", "sparkles"]
	for layer in DEPTH_LAYERS:
		layer_names.append(str(layer))
	if ECHO_KINDS.has(fx_kind):
		layer_names.append("echo_ring")
	layer_names.append(str(EXTRA_LAYERS.get(fx_kind, "accent")))
	_seed_motes()
	queue_redraw()

func _process(delta: float) -> void:
	age += delta
	if age >= duration:
		queue_free()
		return
	queue_redraw()

func _style() -> Dictionary:
	return STYLES.get(kind, STYLES["moon_muzzle"])

func _ground_center() -> Vector2:
	var style: Dictionary = _style()
	var center: Vector2 = style["center"]
	if bool(style["ellipse"]):
		return Vector2(center.x, 2.0)
	return Vector2(center.x, center.y + 10.0)

func _seed_motes() -> void:
	motes.clear()
	var base_angle: float = direction.angle()
	var style: Dictionary = _style()
	var lift: float = float(style["lift"])
	# Debris with real ballistic arcs: launched up/out, gravity pulls it
	# back toward its ground shadow (drawn in _draw_motes).
	var debris: int = 2 if TRAIL_KINDS.has(kind) else 6
	if kind in ["moon_muzzle", "fire_muzzle"]:
		debris = 5
	for i in range(debris):
		var angle: float = base_angle + randf_range(-1.1, 1.1) if kind in ["moon_muzzle", "fire_muzzle"] else randf_range(0.0, TAU)
		var speed: float = randf_range(46.0, 118.0)
		var shape: String = str(style["orbit"])
		if shape == "rune":
			shape = "shard"
		motes.append({
			"shape": shape,
			"origin": Vector2(cos(angle) * 6.0, -lift * 0.7 + sin(angle) * 4.0),
			"vel": Vector2(cos(angle) * speed, randf_range(-128.0, -64.0)),
			"size": randf_range(4.2, 8.2),
			"rot": angle,
			"spin": randf_range(-7.0, 7.0),
			"phase": randf_range(0.0, TAU),
			"color": accent_color if i % 2 == 0 else glow_color
		})
	if kind == "fire_impact":
		for i in range(2):
			motes.append({
				"shape": "smoke",
				"origin": Vector2(randf_range(-10.0, 10.0), -14.0),
				"vel": Vector2(randf_range(-12.0, 12.0), randf_range(-58.0, -40.0)),
				"size": randf_range(6.0, 9.0),
				"rot": 0.0, "spin": 0.0, "phase": 0.0,
				"color": Color(0.23, 0.20, 0.20)
			})
	var spark_count: int = 1 if TRAIL_KINDS.has(kind) else 4
	var center: Vector2 = style["center"]
	for i in range(spark_count):
		var angle: float = randf_range(0.0, TAU)
		motes.append({
			"shape": "spark",
			"origin": center + Vector2.from_angle(angle) * glow_radius * randf_range(0.4, 0.85),
			"vel": Vector2.from_angle(angle) * randf_range(12.0, 30.0) + Vector2(0.0, -18.0),
			"size": randf_range(5.5, 9.0),
			"rot": 0.0, "spin": 0.0,
			"phase": randf_range(0.0, TAU),
			"color": accent_color
		})
	if motes.size() > MAX_MOTES:
		motes.resize(MAX_MOTES)

func _draw() -> void:
	var t: float = clampf(age / maxf(duration, 0.001), 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - t, 3.0)
	var fade: float = 1.0 - t * t
	var env: float = envelope_at(t)
	_draw_ground(t, ease_out, env)
	_draw_reflection(t, ease_out, env)
	_draw_orbiters(false, t, ease_out, env)
	var beam_h: float = float(_style()["beam"])
	if beam_h > 0.0:
		_draw_beam(beam_h * 1.15, glow_radius * 0.60, t, ease_out, env)
	_draw_bloom(t, ease_out, env)
	_draw_glow_halo(t, ease_out, env)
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
			_draw_trail(t, fade, true)
		"fire_trail":
			_draw_trail(t, fade, false)
		"strength_burst":
			_draw_strength_burst(t, ease_out, fade)
		"jade_activate":
			_draw_jade_activate(t, ease_out, fade)
		"jade_shatter":
			_draw_jade_shatter(t, ease_out, fade)
		"heal_bloom":
			_draw_heal_bloom(t, ease_out, fade)
		"speed_burst":
			_draw_speed_burst(t, ease_out, fade)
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
	_draw_orbiters(true, t, ease_out, env)
	_draw_motes(t, fade)
	_draw_front_haze(ease_out, env)

# ---------------------------------------------------------------- helpers

func _c(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, clampf(alpha, 0.0, 1.0))

func _mix(a: Color, b: Color, w: float, alpha: float) -> Color:
	return Color(lerpf(a.r, b.r, w), lerpf(a.g, b.g, w), lerpf(a.b, b.b, w), clampf(alpha, 0.0, 1.0))

# Adaptive gradient quality: full softness when the screen is calm, fewer
# concentric steps when a fight floods the live-FX budget.
func _soft_steps() -> int:
	if _live_count > 48:
		return 5
	if _live_count > 28:
		return 7
	return SOFT_GRADIENT_STEPS

# Smooth radial gradient disc (fake bloom / volumetric glow). Alpha follows
# a smoothstep falloff and colour warms toward the accent at the centre, so
# there are no visible band edges like flat polygon fills.
func _soft_disc(center: Vector2, radius: float, base: Color, accent: Color, alpha: float) -> void:
	if radius <= 0.5 or alpha <= 0.003:
		return
	var steps: int = _soft_steps()
	for i in range(steps):
		var w: float = float(i) / float(steps)
		var r: float = radius * (1.0 - w * 0.92)
		var falloff: float = w * w * (3.0 - 2.0 * w)
		draw_circle(center, r, _mix(base, accent, w, alpha * (0.10 + 0.55 * falloff) / float(steps) * 4.0))

func _soft_ellipse(center: Vector2, rx: float, ry: float, base: Color, accent: Color, alpha: float) -> void:
	if rx <= 0.5 or alpha <= 0.003:
		return
	var steps: int = _soft_steps()
	for i in range(steps):
		var w: float = float(i) / float(steps)
		var r: float = rx * (1.0 - w * 0.90)
		var falloff: float = w * w * (3.0 - 2.0 * w)
		_filled_ellipse(center, r, ry * (1.0 - w * 0.90),
			_mix(base, accent, w, alpha * (0.10 + 0.55 * falloff) / float(steps) * 4.0), 40)

# Feathered stroke: wide faint passes under a bright core line, so rays,
# cracks and ring edges glow instead of ending in a hard 1px edge.
func _feather_line(from_pt: Vector2, to_pt: Vector2, base: Color, accent: Color, alpha: float, width: float) -> void:
	draw_line(from_pt, to_pt, _c(base, alpha * 0.14), width * 3.0, true)
	draw_line(from_pt, to_pt, _c(base, alpha * 0.30), width * 1.8, true)
	draw_line(from_pt, to_pt, _c(accent, alpha), width, true)

func _feather_polyline(points: PackedVector2Array, base: Color, accent: Color, alpha: float, width: float) -> void:
	draw_polyline(points, _c(base, alpha * 0.14), width * 3.0, true)
	draw_polyline(points, _c(base, alpha * 0.30), width * 1.8, true)
	draw_polyline(points, _c(accent, alpha), width, true)

# Quad with per-vertex colours: true smooth gradient (used for the light
# column and prism walls) instead of stacked flat bands.
func _gradient_quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col_a: Color, col_b: Color, col_c: Color, col_d: Color) -> void:
	draw_polygon(PackedVector2Array([a, b, c, d]), PackedColorArray([col_a, col_b, col_c, col_d]))

func _filled_ellipse(center: Vector2, rx: float, ry: float, color: Color, segments: int = 32) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(segments):
		var a: float = float(i) * TAU / float(segments)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)

func _ellipse_ring(center: Vector2, rx: float, ry: float, color: Color, width: float, segments: int = 40) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(segments + 1):
		var a: float = float(i) * TAU / float(segments)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, color, width, true)

# Thick perspective ring: stacked ellipse strokes fading outward, so the
# shockwave reads as a band of light lying on the ground, not a wire circle.
func _ground_ring(center: Vector2, rx: float, base: Color, accent: Color, alpha: float, thick: float = 9.0) -> void:
	var ry: float = rx * 0.48
	for i in range(7):
		var w: float = float(i) / 6.0
		var r: float = rx * (0.82 + 0.06 * float(i))
		var a: float = alpha * (0.10 + 0.34 * sin(w * PI))
		_ellipse_ring(center, r, r * 0.48, _mix(base, accent, w, a), thick * (1.0 - 0.10 * float(i)), 48)
	_ellipse_ring(center, rx, ry, _c(accent, alpha * 0.80), 1.8, 48)

func _draw_ground(t: float, ease_out: float, env: float) -> void:
	var ground: Vector2 = _ground_center()
	var radius: float = glow_radius * (0.62 + 0.55 * ease_out)
	# Contact shadow first: grounds the effect in the world.
	_soft_ellipse(ground + Vector2(0, 3), radius * 0.98, radius * 0.38,
		Color(0.02, 0.05, 0.06), Color(0.02, 0.05, 0.06), env * 0.85)
	# Light pool: smooth radial gradient lying on the ground plane.
	_soft_ellipse(ground, radius * 1.22, radius * 0.58, glow_color, accent_color, env * 0.55)
	if bool(_style()["ellipse"]):
		_ground_ring(ground, radius, glow_color, accent_color, env * 0.9)
		if ECHO_KINDS.has(kind):
			var t2: float = clampf((t - 0.16) / 0.84, 0.0, 1.0)
			if t2 > 0.0:
				var echo_r: float = glow_radius * lerpf(0.55, 1.85, 1.0 - pow(1.0 - t2, 3.0))
				_ground_ring(ground, echo_r, glow_color, accent_color, (1.0 - t2) * 0.5, 5.0)

# Vertical light column: horizontal gradient bands, wide and bright at the
# ground, tapering and fading with height, plus a white-hot core shaft.
func _draw_beam(height: float, half_w: float, t: float, ease_out: float, env: float) -> void:
	var ground: Vector2 = _ground_center()
	var top_y: float = ground.y - height * (0.35 + 0.65 * ease_out)
	var bands: int = 10
	for i in range(bands):
		var v0: float = float(i) / float(bands)
		var v1: float = float(i + 1) / float(bands)
		var y0: float = lerpf(ground.y, top_y, v0)
		var y1: float = lerpf(ground.y, top_y, v1)
		var w0: float = half_w * (1.0 - 0.62 * v0) * (0.75 + 0.25 * ease_out)
		var w1: float = half_w * (1.0 - 0.62 * v1) * (0.75 + 0.25 * ease_out)
		var sway0: float = sin(age * 7.0 + v0 * 4.0 + _seed) * 2.2 * v0
		var sway1: float = sin(age * 7.0 + v1 * 4.0 + _seed) * 2.2 * v1
		var a0: float = env * 0.30 * pow(1.0 - v0, 1.5)
		var a1: float = env * 0.30 * pow(1.0 - v1, 1.5)
		var edge0: Color = _mix(glow_color, accent_color, v0, 0.0)
		var edge1: Color = _mix(glow_color, accent_color, v1, 0.0)
		var mid0: Color = _mix(glow_color, accent_color, v0, a0)
		var mid1: Color = _mix(glow_color, accent_color, v1, a1)
		var cx0: float = ground.x + sway0
		var cx1: float = ground.x + sway1
		# Two quads per band give a smooth horizontal falloff (transparent
		# edges, bright axis) on top of the vertical fade: a soft volumetric
		# shaft instead of a flat trapezoid.
		_gradient_quad(Vector2(cx0 - w0, y0), Vector2(cx0, y0), Vector2(cx1, y1), Vector2(cx1 - w1, y1),
			edge0, mid0, mid1, edge1)
		_gradient_quad(Vector2(cx0, y0), Vector2(cx0 + w0, y0), Vector2(cx1 + w1, y1), Vector2(cx1, y1),
			mid0, edge0, edge1, mid1)
		var core0: Color = _mix(accent_color, Color.WHITE, v0 * 0.7, env * 0.34 * pow(1.0 - v0, 1.3))
		var core1: Color = _mix(accent_color, Color.WHITE, v1 * 0.7, env * 0.34 * pow(1.0 - v1, 1.3))
		var core_edge0: Color = Color(core0.r, core0.g, core0.b, 0.0)
		var core_edge1: Color = Color(core1.r, core1.g, core1.b, 0.0)
		_gradient_quad(Vector2(cx0 - w0 * 0.38, y0), Vector2(cx0, y0), Vector2(cx1, y1), Vector2(cx1 - w1 * 0.38, y1),
			core_edge0, core0, core1, core_edge1)
		_gradient_quad(Vector2(cx0, y0), Vector2(cx0 + w0 * 0.38, y0), Vector2(cx1 + w1 * 0.38, y1), Vector2(cx1, y1),
			core0, core_edge0, core_edge1, core1)
	# Rising rings climbing the column sell the upward energy flow.
	for i in range(3):
		var v: float = fmod(t * 1.6 + float(i) / 3.0, 1.0)
		var ring_y: float = lerpf(ground.y - 4.0, top_y + 8.0, v)
		var ring_r: float = half_w * (1.25 - 0.55 * v)
		_ellipse_ring(Vector2(ground.x, ring_y), ring_r, ring_r * 0.36,
			_c(accent_color, env * 0.30 * (1.0 - v)), 4.5, 44)
		_ellipse_ring(Vector2(ground.x, ring_y), ring_r, ring_r * 0.36,
			_c(accent_color, env * 0.55 * (1.0 - v)), 1.8, 44)

func _draw_glow_halo(t: float, ease_out: float, env: float) -> void:
	var style: Dictionary = _style()
	var center: Vector2 = style["center"]
	center.y -= float(style["lift"]) * 0.35 * ease_out
	var pulse: float = 1.0 + 0.07 * sin(age * 16.0 + _seed)
	var radius: float = glow_radius * (0.85 + 0.45 * ease_out) * pulse
	_soft_disc(center, radius, glow_color, accent_color, env * 0.58)

# Fake bloom: a wide, very soft halo plus a faint chromatic fringe (cool
# offset one side, warm the other) like a rendered glow pass. Alpha is
# capped low so it never washes out telegraphs or HP bars.
func _draw_bloom(t: float, ease_out: float, env: float) -> void:
	var style: Dictionary = _style()
	var center: Vector2 = style["center"]
	center.y -= float(style["lift"]) * 0.40 * ease_out
	var radius: float = glow_radius * (1.55 + 0.65 * ease_out)
	var alpha: float = minf(BLOOM_ALPHA_CAP, env * BLOOM_ALPHA_CAP)
	_soft_disc(center + Vector2(-3.0, 0), radius * 0.92, Color(0.35, 0.75, 1.0), accent_color, alpha * 0.55)
	_soft_disc(center + Vector2(3.0, 0), radius * 0.92, Color(1.0, 0.55, 0.45), accent_color, alpha * 0.45)
	_soft_disc(center, radius, glow_color, accent_color, alpha)

# Ground / water reflection: a shimmering vertical streak of the core light
# smeared toward the viewer on the ground plane, broken into wobbling
# segments like light on the pond surface. Kept faint and below the actor.
func _draw_reflection(t: float, ease_out: float, env: float) -> void:
	if TRAIL_KINDS.has(kind):
		return
	var ground: Vector2 = _ground_center()
	var alpha: float = minf(REFLECTION_ALPHA_CAP, env * REFLECTION_ALPHA_CAP)
	var length: float = glow_radius * (1.15 + 0.55 * ease_out)
	var segments: int = 7
	for i in range(segments):
		var v: float = float(i) / float(segments - 1)
		var wobble: float = sin(age * 9.0 + v * 11.0 + _seed) * (2.0 + 5.0 * v)
		var seg_center: Vector2 = ground + Vector2(wobble, 4.0 + v * length)
		var seg_rx: float = glow_radius * lerpf(0.62, 0.30, v) * (0.8 + 0.2 * sin(age * 7.0 + v * 9.0))
		_soft_ellipse(seg_center, seg_rx, seg_rx * 0.30, glow_color, accent_color,
			alpha * (1.0 - v) * 1.6)
	# Ripple rings where the light meets the ground.
	for i in range(2):
		var v: float = fmod(t * 1.4 + float(i) * 0.5, 1.0)
		var ripple_r: float = glow_radius * lerpf(0.55, 1.45, v)
		_ellipse_ring(ground + Vector2(0, 5), ripple_r, ripple_r * 0.42,
			_c(accent_color, alpha * 1.4 * (1.0 - v)), 1.6, 44)

# Thin atmospheric haze in front of the effect's feet: the last depth cue,
# separating the actor plane from the ground behind it.
func _draw_front_haze(ease_out: float, env: float) -> void:
	if TRAIL_KINDS.has(kind):
		return
	var ground: Vector2 = _ground_center()
	_soft_ellipse(ground + Vector2(0, glow_radius * 0.42), glow_radius * (1.05 + 0.3 * ease_out),
		glow_radius * 0.30, glow_color, accent_color, env * 0.10)

# Volumetric sphere: outer glow, shaded body, rim light low-right,
# specular highlight upper-left, white-hot core.
func _draw_orb(center: Vector2, r: float, base: Color, accent: Color, alpha: float) -> void:
	# Outer bloom, then a smooth shaded sphere: gradient steps warm toward
	# the accent, specular hotspot upper-left, feathered rim light low-right.
	_soft_disc(center, r * 2.3, base, accent, alpha * 0.30)
	var steps: int = _soft_steps()
	for i in range(steps):
		var w: float = float(i) / float(steps)
		var rr: float = r * (1.0 - w * 0.86)
		var offset: Vector2 = Vector2(-r * 0.30, -r * 0.32) * w
		draw_circle(center + offset, rr, _mix(base, accent, 0.15 + 0.75 * w, alpha * (0.55 + 0.45 * w)))
	draw_arc(center, r * 0.94, 0.15 * PI, 0.72 * PI, 16, _c(accent, alpha * 0.28), maxf(2.2, r * 0.42), true)
	draw_arc(center, r * 0.94, 0.15 * PI, 0.72 * PI, 16, _c(accent, alpha * 0.75), maxf(1.2, r * 0.20), true)
	_soft_disc(center + Vector2(-r * 0.40, -r * 0.46), r * 0.42, accent, Color.WHITE, alpha * 0.85)
	draw_circle(center + Vector2(-r * 0.42, -r * 0.48), maxf(0.8, r * 0.16), _c(Color.WHITE, alpha))

# Extruded crystal shard: dark side face offset down-right, lit front face,
# bright spine. Reads as a 3D gem instead of a flat diamond.
func _draw_shard(center: Vector2, half_len: float, half_w: float, angle: float, base: Color, accent: Color, alpha: float) -> void:
	var fwd: Vector2 = Vector2.from_angle(angle)
	var side: Vector2 = Vector2(-fwd.y, fwd.x)
	var extrude: Vector2 = Vector2(half_w * 0.55, half_w * 0.75)
	var front: PackedVector2Array = PackedVector2Array([
		center + fwd * half_len, center + side * half_w,
		center - fwd * half_len, center - side * half_w
	])
	var back: PackedVector2Array = PackedVector2Array()
	for pt in front:
		back.append(pt + extrude)
	draw_colored_polygon(back, _mix(base, Color(0.02, 0.06, 0.08), 0.55, alpha * 0.9))
	draw_colored_polygon(PackedVector2Array([front[0], front[1], back[1], back[0]]),
		_mix(base, Color.BLACK, 0.25, alpha * 0.9))
	draw_colored_polygon(PackedVector2Array([front[1], front[2], back[2], back[1]]),
		_mix(base, Color.BLACK, 0.42, alpha * 0.9))
	draw_colored_polygon(front, _mix(base, accent, 0.35, alpha * 0.96))
	draw_colored_polygon(PackedVector2Array([
		center + fwd * half_len, center + side * half_w * 0.45, center - fwd * half_len * 0.55
	]), _mix(accent, Color.WHITE, 0.35, alpha * 0.9))
	draw_line(center - fwd * half_len, center + fwd * half_len, _c(Color.WHITE, alpha * 0.85), 1.4, true)

func _draw_petal(center: Vector2, size: float, angle: float, base: Color, accent: Color, alpha: float) -> void:
	var fwd: Vector2 = Vector2.from_angle(angle)
	var side: Vector2 = Vector2(-fwd.y, fwd.x)
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(9):
		var v: float = float(i) / 8.0
		var w: float = sin(v * PI) * size * 0.52
		pts.append(center + fwd * (v - 0.5) * size * 2.0 + side * w)
	for i in range(8, -1, -1):
		var v: float = float(i) / 8.0
		var w: float = sin(v * PI) * size * 0.30
		pts.append(center + fwd * (v - 0.5) * size * 2.0 - side * w)
	draw_colored_polygon(pts, _mix(base, accent, 0.3, alpha * 0.92))
	draw_line(center - fwd * size * 0.8, center + fwd * size * 0.9, _c(accent, alpha * 0.8), 1.3, true)

# Orbiters around the vertical axis. front=false draws the far half
# (smaller, dimmer, higher on screen) before the core; front=true draws
# the near half after it. Each casts a soft shadow on the ground ellipse.
func _draw_orbiters(front: bool, t: float, ease_out: float, env: float) -> void:
	var style: Dictionary = _style()
	var count: int = int(style["orbits"])
	if count <= 0:
		return
	var ground: Vector2 = _ground_center()
	var lift: float = float(style["lift"]) * (0.45 + 0.55 * ease_out)
	var orbit_r: float = glow_radius * (0.72 + 0.38 * ease_out)
	var speed: float = 5.2 if kind in ["speed_burst", "sword_launch", "jade_shatter"] else 3.6
	if kind in ["heal_bloom", "wing_launch"]:
		speed = -3.0
	var shape: String = str(style["orbit"])
	for i in range(count):
		var a: float = _seed + float(i) * TAU / float(count) + age * speed
		var depth: float = sin(a)
		if (depth > 0.0) != front:
			continue
		var depth01: float = (depth + 1.0) * 0.5
		var x: float = ground.x + cos(a) * orbit_r
		var ground_y: float = ground.y + depth * orbit_r * 0.48
		var bob: float = sin(age * 6.0 + float(i) * 1.7) * 2.5
		var pos: Vector2 = Vector2(x, ground_y - lift - bob)
		var scale_f: float = lerpf(0.55, 1.30, depth01)
		var alpha: float = env * lerpf(0.45, 1.0, depth01)
		var size: float = glow_radius * 0.20 * scale_f
		_soft_ellipse(Vector2(x, ground_y + 2.0), size * 1.25, size * 0.46,
			Color(0.02, 0.05, 0.06), Color(0.02, 0.05, 0.06), alpha * 0.75)
		_soft_ellipse(Vector2(x, ground_y + 2.0), size * 0.9, size * 0.34,
			glow_color, accent_color, alpha * 0.45)
		if front:
			_soft_disc(pos, size * 2.0, glow_color, accent_color, alpha * 0.22)
		# Atmospheric perspective: far orbiters cool and desaturate toward
		# the background haze; near ones keep full saturation.
		var orb_glow: Color = glow_color if front else _mix(glow_color, Color(0.45, 0.58, 0.72), 0.45, 1.0)
		var orb_accent: Color = accent_color if front else _mix(accent_color, Color(0.55, 0.66, 0.78), 0.40, 1.0)
		# Tangential motion streak behind each orbiter, along its orbit.
		var tangent: Vector2 = Vector2(-sin(a), cos(a) * 0.48) * signf(speed)
		_feather_line(pos - tangent * size * 1.9, pos, orb_glow, orb_accent, alpha * 0.45, size * 0.42)
		match shape:
			"shard":
				_draw_shard(pos, size * 1.5, size * 0.55, a + PI * 0.5, orb_glow, orb_accent, alpha)
			"petal":
				_draw_petal(pos, size * 1.15, a + PI * 0.5 + sin(age * 5.0 + float(i)) * 0.4, orb_glow, orb_accent, alpha)
			"feather":
				_draw_petal(pos, size * 1.35, a + PI * 0.62, Color(0.96, 0.94, 0.86), accent_color, alpha)
			"rune":
				_draw_shard(pos, size * 1.25, size * 0.42, -PI * 0.5 + sin(age * 4.0 + float(i)) * 0.3, orb_glow, orb_accent, alpha)
				draw_circle(pos, size * 0.30, _c(Color.WHITE, alpha * 0.9))
			"ember":
				_draw_orb(pos, size * 0.72, Color(1.0, 0.38, 0.06), Color(1.0, 0.86, 0.36), alpha)
			_:
				_draw_orb(pos, size * 0.78, orb_glow, orb_accent, alpha)

func _draw_rays(center: Vector2, count: int, length: float, base: Color, accent: Color, alpha: float, rot: float) -> void:
	for i in range(count):
		var a: float = rot + float(i) * TAU / float(count)
		var dir_v: Vector2 = Vector2(cos(a), sin(a) * 0.72)
		var from_pt: Vector2 = center + dir_v * length * 0.35
		var to_pt: Vector2 = center + dir_v * length
		_feather_line(from_pt, to_pt, base, accent, alpha * 0.85, 1.8)

# Filled crescent blade with gradient layers and a hot edge.
func _draw_crescent(center: Vector2, radius: float, angle: float, alpha: float) -> void:
	_soft_disc(center, radius * 1.35, glow_color, accent_color, alpha * 0.30)
	for layer in range(3):
		var w: float = float(layer) / 2.0
		var r: float = radius * (1.0 - 0.16 * float(layer))
		var pts: PackedVector2Array = PackedVector2Array()
		var span: float = lerpf(1.45, 1.05, w)
		for i in range(17):
			var a: float = angle - span + 2.0 * span * float(i) / 16.0
			pts.append(center + Vector2.from_angle(a) * r)
		for i in range(16, -1, -1):
			var a: float = angle - span + 2.0 * span * float(i) / 16.0
			var inner_r: float = r * (0.52 + 0.30 * pow(absf(float(i) / 16.0 - 0.5) * 2.0, 1.6))
			pts.append(center + Vector2.from_angle(a) * inner_r - Vector2.from_angle(angle) * r * 0.10)
		var col: Color = _mix(glow_color, accent_color, w, alpha * (0.55 + 0.40 * w))
		if layer == 2:
			col = _mix(accent_color, Color.WHITE, 0.5, alpha)
		draw_colored_polygon(pts, col)

# Layered teardrop flame with wobbling silhouette and white-hot heart.
func _draw_flame(origin: Vector2, angle: float, reach: float, half_w: float, alpha: float) -> void:
	var fwd: Vector2 = Vector2.from_angle(angle)
	_soft_disc(origin + fwd * reach * 0.30, half_w * 1.9, Color(1.0, 0.42, 0.08),
		Color(1.0, 0.85, 0.40), alpha * 0.34)
	var side: Vector2 = Vector2(-fwd.y, fwd.x)
	var layers: Array = [
		[1.0, 1.0, Color(0.92, 0.20, 0.05), 0.75],
		[0.80, 0.72, Color(1.0, 0.48, 0.10), 0.92],
		[0.58, 0.46, Color(1.0, 0.78, 0.24), 0.98],
		[0.36, 0.26, Color(1.0, 0.96, 0.62), 1.0]
	]
	for li in range(layers.size()):
		var layer: Array = layers[li]
		var pts: PackedVector2Array = PackedVector2Array()
		for i in range(13):
			var v: float = float(i) / 12.0
			var wobble: float = sin(age * 26.0 + v * 7.0 + float(li) * 1.3) * half_w * 0.16 * v
			var w: float = sin(pow(v, 0.72) * PI) * half_w * float(layer[1])
			pts.append(origin + fwd * (v * reach * float(layer[0]) - reach * 0.18) + side * (w + wobble))
		for i in range(12, -1, -1):
			var v: float = float(i) / 12.0
			var wobble: float = sin(age * 26.0 + v * 7.0 + float(li) * 1.3) * half_w * 0.16 * v
			var w: float = sin(pow(v, 0.72) * PI) * half_w * float(layer[1])
			pts.append(origin + fwd * (v * reach * float(layer[0]) - reach * 0.18) - side * (w - wobble))
		draw_colored_polygon(pts, _c(layer[2], alpha * float(layer[3])))

# Curved light ribbon: control points are Catmull-Rom smoothed, then drawn
# as a soft under-glow pass plus a core whose width and colour taper along
# the curve -- a flowing band of light, not connected straight segments.
func _draw_ribbon(points: Array, head_w: float, base: Color, accent: Color, alpha: float) -> void:
	head_w *= 1.35
	if points.size() < 2:
		return
	var smooth: Array = []
	var subdiv: int = 4
	for i in range(points.size() - 1):
		var p0: Vector2 = points[maxi(0, i - 1)]
		var p1: Vector2 = points[i]
		var p2: Vector2 = points[i + 1]
		var p3: Vector2 = points[mini(points.size() - 1, i + 2)]
		for j in range(subdiv):
			var u: float = float(j) / float(subdiv)
			var u2: float = u * u
			var u3: float = u2 * u
			smooth.append(0.5 * ((2.0 * p1) + (-p0 + p2) * u
				+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u3))
	smooth.append(points[points.size() - 1])
	for pass_i in range(3):
		for i in range(smooth.size() - 1):
			var w0: float = float(i) / float(maxi(1, smooth.size() - 1))
			var taper: float = pow(1.0 - w0, 0.8)
			var width: float
			var col: Color
			if pass_i == 0:
				width = head_w * taper * 3.2
				col = _c(base, alpha * 0.10 * taper)
			elif pass_i == 1:
				width = head_w * taper * 1.9
				col = _mix(base, accent, w0, alpha * 0.28 * taper)
			else:
				width = head_w * taper
				col = _mix(accent, Color.WHITE, taper * 0.55, alpha * (0.35 + 0.65 * taper))
			if width < 0.4:
				continue
			draw_line(smooth[i], smooth[i + 1], col, width, true)
			draw_circle(smooth[i], width * 0.5, col)

# ------------------------------------------------------------------- kinds

func _draw_moon_muzzle(t: float, ease_out: float, fade: float) -> void:
	var angle: float = direction.angle()
	var center: Vector2 = direction * (6.0 + 14.0 * ease_out) + Vector2(0, -6)
	# Light cone thrown forward.
	var side: Vector2 = Vector2(-direction.y, direction.x)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, -6), center + direction * 34.0 + side * 17.0, center + direction * 34.0 - side * 17.0
	]), _c(glow_color, fade * 0.13))
	_draw_crescent(center - direction * 13.0, 15.0 + 9.0 * ease_out, angle, fade * 0.45)
	_draw_crescent(center, 19.0 + 13.0 * ease_out, angle, fade)
	_draw_orb(Vector2(0, -6), 6.5 * (1.0 - 0.4 * t), glow_color, accent_color, fade)
	_draw_rays(center, 5, 30.0 * ease_out, glow_color, accent_color, fade * 0.7, angle)

func _draw_moon_impact(t: float, ease_out: float, fade: float) -> void:
	var center: Vector2 = Vector2(0, -14.0 - 8.0 * ease_out)
	_draw_orb(center, lerpf(9.0, 15.0, ease_out) * (1.0 - 0.35 * t), glow_color, accent_color, fade)
	_draw_crescent(center, lerpf(16.0, 34.0, ease_out), direction.angle() + PI, fade * 0.95)
	_draw_rays(center, 8, lerpf(22.0, 52.0, ease_out), glow_color, accent_color, fade * 0.8, _seed + age * 2.0)

func _draw_fire_muzzle(t: float, ease_out: float, fade: float) -> void:
	var angle: float = direction.angle()
	var origin: Vector2 = Vector2(0, -6)
	var side: Vector2 = Vector2(-direction.y, direction.x)
	draw_colored_polygon(PackedVector2Array([
		origin, origin + direction * 46.0 + side * 19.0, origin + direction * 46.0 - side * 19.0
	]), _c(Color(1.0, 0.45, 0.10), fade * 0.12))
	_draw_flame(origin, angle, lerpf(36.0, 60.0, ease_out), 18.0 * (1.0 - 0.3 * t), fade)
	_draw_orb(origin, 6.0 * (1.0 - 0.35 * t), Color(1.0, 0.42, 0.08), Color(1.0, 0.90, 0.45), fade)

func _draw_fire_impact(t: float, ease_out: float, fade: float) -> void:
	var center: Vector2 = Vector2(0, -16.0 - 10.0 * ease_out)
	var r: float = lerpf(13.0, 24.0, ease_out) * (1.0 - 0.30 * t)
	# Fireball body with licking flame tongues around the rim.
	for i in range(7):
		var a: float = _seed + float(i) * TAU / 7.0 + age * 3.0
		var tongue_origin: Vector2 = center + Vector2.from_angle(a) * r * 0.55
		_draw_flame(tongue_origin, a, r * 1.15, r * 0.34, fade * 0.85)
	_draw_orb(center, r, Color(1.0, 0.40, 0.06), Color(1.0, 0.88, 0.40), fade)
	_draw_rays(center, 8, lerpf(26.0, 58.0, ease_out), Color(1.0, 0.5, 0.1), accent_color, fade * 0.75, _seed)

func _draw_trail(t: float, fade: float, moon: bool) -> void:
	var side: Vector2 = Vector2(-direction.y, direction.x)
	var points: Array = []
	for i in range(6):
		var v: float = float(i) / 5.0
		points.append(-direction * (4.0 + v * 34.0) + side * sin(v * 5.0 + age * 14.0) * 3.5 + Vector2(0, -v * 5.0))
	_draw_ribbon(points, 7.0 * (1.0 - 0.4 * t), glow_color, accent_color, fade * 0.85)
	if moon:
		_draw_crescent(Vector2(0, -2), 11.0 - 3.0 * t, direction.angle(), fade * 0.9)
	else:
		_draw_flame(Vector2(-8, 0), direction.angle(), 24.0 * (1.0 - 0.35 * t), 8.0, fade * 0.9)
	_draw_orb(Vector2.ZERO, 4.2 * (1.0 - 0.4 * t), glow_color, accent_color, fade)

func _draw_strength_burst(t: float, ease_out: float, fade: float) -> void:
	var ground: Vector2 = _ground_center()
	# Glowing ground cracks radiating in perspective.
	for i in range(7):
		var a: float = float(i) * TAU / 7.0 + 0.3
		var dir_v: Vector2 = Vector2(cos(a), sin(a) * 0.48)
		var mid: Vector2 = ground + dir_v * (24.0 + 22.0 * ease_out) + Vector2(sin(float(i) * 2.7) * 6.0, 0)
		var tip: Vector2 = ground + dir_v * (42.0 + 40.0 * ease_out) + Vector2(sin(float(i) * 4.1) * 9.0, 0)
		_feather_polyline(PackedVector2Array([ground, mid, tip]), glow_color, accent_color, fade * 0.9, 2.0)
	# Ring of small light pillars erupting around the actor.
	for i in range(8):
		var a: float = float(i) * TAU / 8.0 + age * 1.2
		var px: float = ground.x + cos(a) * glow_radius * 0.95 * ease_out
		var py: float = ground.y + sin(a) * glow_radius * 0.38 * ease_out
		var pillar_h: float = (30.0 + 16.0 * sin(float(i) * 2.3)) * ease_out * (1.0 - 0.4 * t)
		var pillar_w: float = 7.5 * (0.7 + 0.3 * (sin(a) + 1.0) * 0.5)
		var pillar_edge: Color = _mix(glow_color, accent_color, 0.4, 0.0)
		var pillar_mid: Color = _mix(glow_color, accent_color, 0.4, fade * 0.50)
		var pillar_top: Color = _mix(accent_color, Color.WHITE, 0.4, fade * 0.10)
		_gradient_quad(Vector2(px - pillar_w, py), Vector2(px, py),
			Vector2(px, py - pillar_h), Vector2(px - pillar_w * 0.35, py - pillar_h),
			pillar_edge, pillar_mid, pillar_top, pillar_edge)
		_gradient_quad(Vector2(px, py), Vector2(px + pillar_w, py),
			Vector2(px + pillar_w * 0.35, py - pillar_h), Vector2(px, py - pillar_h),
			pillar_mid, pillar_edge, pillar_edge, pillar_top)
		_feather_line(Vector2(px, py), Vector2(px, py - pillar_h), glow_color, accent_color, fade * 0.8, 2.0)
	_draw_orb(Vector2(0, -30.0 - 10.0 * ease_out), 10.0 * (1.0 - 0.3 * t), glow_color, accent_color, fade * 0.95)
	_draw_rays(Vector2(0, -30), 8, lerpf(24.0, 54.0, ease_out), glow_color, accent_color, fade * 0.7, _seed + age * 1.5)

func _hex_points(center: Vector2, radius: float, rot: float, squash: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(6):
		var a: float = rot + float(i) * TAU / 6.0
		pts.append(center + Vector2(cos(a) * radius, sin(a) * radius * squash))
	return pts

func _draw_jade_activate(t: float, ease_out: float, fade: float) -> void:
	# Extruded hex prism hovering and slowly turning above the ground ring:
	# top face, translucent side walls down to a squashed base hex.
	var top_center: Vector2 = Vector2(0, -58.0 - 12.0 * ease_out)
	var hex_r: float = lerpf(20.0, 42.0, ease_out)
	var rot: float = _seed + age * 1.6
	var top: PackedVector2Array = _hex_points(top_center, hex_r, rot, 0.62)
	var base: PackedVector2Array = _hex_points(Vector2(0, -8), hex_r * 1.06, rot, 0.40)
	for i in range(6):
		var j: int = (i + 1) % 6
		var shade: float = 0.5 + 0.5 * cos(rot + float(i) * TAU / 6.0)
		_gradient_quad(top[i], top[j], base[j], base[i],
			_mix(glow_color, accent_color, shade, fade * (0.16 + 0.16 * shade)),
			_mix(glow_color, accent_color, shade, fade * (0.16 + 0.16 * shade)),
			_mix(glow_color, accent_color, shade, fade * 0.02),
			_mix(glow_color, accent_color, shade, fade * 0.02))
		draw_line(top[i], base[i], _c(accent_color, fade * 0.55), 1.6, true)
	draw_colored_polygon(top, _c(glow_color, fade * 0.20))
	var top_ring: PackedVector2Array = PackedVector2Array(top)
	top_ring.append(top[0])
	draw_polyline(top_ring, _c(accent_color, fade * 0.95), 2.6, true)
	var inner: PackedVector2Array = _hex_points(top_center, hex_r * 0.58, -rot * 1.4, 0.62)
	var inner_ring: PackedVector2Array = PackedVector2Array(inner)
	inner_ring.append(inner[0])
	draw_polyline(inner_ring, _c(Color.WHITE, fade * 0.7), 1.8, true)
	for pt in top:
		_draw_orb(pt, 3.0, glow_color, accent_color, fade)
	_draw_orb(top_center, 8.5 * (1.0 - 0.25 * t), glow_color, accent_color, fade)

func _draw_jade_shatter(t: float, ease_out: float, fade: float) -> void:
	var center: Vector2 = Vector2(0, -40.0)
	_draw_orb(center, lerpf(14.0, 6.0, ease_out), glow_color, accent_color, fade)
	_draw_rays(center, 9, lerpf(20.0, 60.0, ease_out), glow_color, accent_color, fade * 0.85, _seed)
	var ring: PackedVector2Array = _hex_points(center, lerpf(24.0, 52.0, ease_out), 0.3 + age * 2.2, 0.66)
	ring.append(ring[0])
	draw_polyline(ring, _c(accent_color, fade * 0.8), 2.4, true)

func _draw_heal_bloom(t: float, ease_out: float, fade: float) -> void:
	# Helix of rising rings + a blooming lotus of petals at the top.
	var ground: Vector2 = _ground_center()
	for i in range(4):
		var v: float = fmod(t * 1.3 + float(i) / 4.0, 1.0)
		var ring_y: float = lerpf(ground.y - 6.0, ground.y - 78.0, v)
		var ring_r: float = lerpf(44.0, 20.0, v) * (0.6 + 0.4 * ease_out)
		_ground_ring(Vector2(ground.x, ring_y), ring_r, glow_color, accent_color,
			fade * 0.75 * (1.0 - v), 4.5)
	var bloom_center: Vector2 = Vector2(0, -62.0 - 14.0 * ease_out)
	for i in range(8):
		var a: float = float(i) * TAU / 8.0 + age * 1.1
		var petal_pos: Vector2 = bloom_center + Vector2(cos(a) * 23.0 * ease_out, sin(a) * 10.0 * ease_out)
		_draw_petal(petal_pos, 15.0 * ease_out, a + PI * 0.5, glow_color, accent_color, fade * 0.95)
	_draw_orb(bloom_center, 7.0 * (1.0 - 0.25 * t), glow_color, accent_color, fade)

func _draw_speed_burst(t: float, ease_out: float, fade: float) -> void:
	# Curved wind ribbons whipping around the actor in perspective.
	var ground: Vector2 = _ground_center()
	for ribbon in range(3):
		var points: Array = []
		var phase: float = _seed + float(ribbon) * TAU / 3.0
		for i in range(9):
			var v: float = float(i) / 8.0
			var a: float = phase + age * 7.0 - v * 2.4
			var r: float = glow_radius * (0.85 + 0.25 * ease_out)
			points.append(Vector2(ground.x + cos(a) * r,
				ground.y + sin(a) * r * 0.48 - 26.0 - 14.0 * sin(v * PI) + float(ribbon) * 7.0))
		_draw_ribbon(points, 6.5, glow_color, accent_color, fade * 0.9)
	var side: Vector2 = Vector2(-direction.y, direction.x)
	for i in range(3):
		var chev_center: Vector2 = Vector2(0, -30) - direction * (20.0 + float(i) * 16.0 + 22.0 * t)
		var s: float = 13.0 - float(i) * 2.5
		draw_polyline(PackedVector2Array([
			chev_center - direction * s + side * s,
			chev_center + direction * s * 0.5,
			chev_center - direction * s - side * s
		]), _c(accent_color, fade * (0.85 - float(i) * 0.22)), 4.5 - float(i), true)

func _draw_speed_afterimage(t: float, fade: float) -> void:
	var body: PackedVector2Array = PackedVector2Array([
		Vector2(-8, -48), Vector2(-13, -41), Vector2(-12, -20),
		Vector2(-8, -9), Vector2(8, -9), Vector2(12, -20),
		Vector2(13, -41), Vector2(8, -48)
	])
	for ghost in range(3, 0, -1):
		var offset: Vector2 = -direction * (13.0 * float(ghost)) + Vector2(0, -2.0 * float(ghost))
		var pts: PackedVector2Array = PackedVector2Array()
		for pt in body:
			pts.append(pt + offset)
		draw_colored_polygon(pts, _mix(glow_color, accent_color, float(ghost) / 3.0,
			fade * (0.30 - float(ghost) * 0.07)))
	draw_colored_polygon(body, _c(glow_color, fade * 0.38))
	var outline: PackedVector2Array = PackedVector2Array(body)
	outline.append(body[0])
	draw_polyline(outline, _c(accent_color, fade * 0.8), 2.0, true)
	var points: Array = []
	for i in range(6):
		var v: float = float(i) / 5.0
		points.append(Vector2(0, -24) - direction * (8.0 + v * 52.0) + Vector2(0, sin(v * 6.0 + age * 16.0) * 4.0))
	_draw_ribbon(points, 6.0, glow_color, accent_color, fade * 0.8)

func _draw_scout_pulse(t: float, ease_out: float, fade: float) -> void:
	# Perspective radar: the pulse is an ellipse lying on the ground,
	# expanding far, with a sweeping wedge and blips that beam upward.
	var ground: Vector2 = _ground_center()
	var outer_r: float = lerpf(24.0, 205.0, ease_out)
	_ground_ring(ground, outer_r, glow_color, accent_color, fade * 0.95, 6.0)
	var t2: float = clampf((t - 0.12) / 0.88, 0.0, 1.0)
	if t2 > 0.0:
		_ground_ring(ground, lerpf(18.0, 158.0, 1.0 - pow(1.0 - t2, 3.0)),
			glow_color, accent_color, (1.0 - t2) * 0.55, 4.5)
	var sweep_a: float = -PI * 0.5 + t * TAU * 1.3
	var wedge: PackedVector2Array = PackedVector2Array([ground])
	for i in range(9):
		var a: float = sweep_a - 0.6 + 0.6 * float(i) / 8.0
		wedge.append(ground + Vector2(cos(a) * outer_r * 0.96, sin(a) * outer_r * 0.48 * 0.96))
	var wedge_colors: PackedColorArray = PackedColorArray()
	wedge_colors.append(_c(accent_color, fade * 0.30))
	for i in range(9):
		var edge_fade: float = sin(float(i) / 8.0 * PI)
		wedge_colors.append(_c(glow_color, fade * 0.05 * edge_fade))
	draw_polygon(wedge, wedge_colors)
	var sweep_tip: Vector2 = ground + Vector2(cos(sweep_a) * outer_r, sin(sweep_a) * outer_r * 0.48)
	_feather_line(ground, sweep_tip, glow_color, accent_color, fade * 0.85, 2.2)
	for i in range(5):
		var blip_a: float = float(i) * 1.27 + 0.5 + _seed
		var blip_r: float = outer_r * (0.40 + 0.12 * float(i % 3))
		var blip_ground: Vector2 = ground + Vector2(cos(blip_a) * blip_r, sin(blip_a) * blip_r * 0.48)
		var pulse: float = pow(maxf(0.0, cos(sweep_a - blip_a)), 5.0)
		if pulse > 0.04:
			draw_line(blip_ground, blip_ground + Vector2(0, -26.0 * pulse), _c(accent_color, fade * pulse * 0.8), 2.0, true)
			_draw_orb(blip_ground + Vector2(0, -28.0 * pulse), 3.4, glow_color, accent_color, fade * pulse)
	_draw_orb(ground + Vector2(0, -34.0 - 10.0 * ease_out), 7.5, glow_color, accent_color, fade)

func _draw_sword_launch(t: float, ease_out: float, fade: float) -> void:
	# Extruded energy blade rising out of the ground ring, rune shards in
	# orbit (drawn by the orbiter pass), light column behind it.
	var rise: float = ease_out
	var tip_y: float = lerpf(-44.0, -126.0, rise)
	var base_y: float = lerpf(-16.0, -34.0, rise)
	var half_w: float = 12.5 * (1.0 - 0.35 * t)
	var extrude: Vector2 = Vector2(5.0, 4.0)
	var front: PackedVector2Array = PackedVector2Array([
		Vector2(0, tip_y), Vector2(half_w, lerpf(tip_y, base_y, 0.42)),
		Vector2(half_w * 0.55, base_y), Vector2(-half_w * 0.55, base_y),
		Vector2(-half_w, lerpf(tip_y, base_y, 0.42))
	])
	var back: PackedVector2Array = PackedVector2Array()
	for pt in front:
		back.append(pt + extrude)
	draw_colored_polygon(back, _mix(glow_color, Color(0.03, 0.10, 0.16), 0.6, fade * 0.9))
	draw_colored_polygon(PackedVector2Array([front[1], front[2], back[2], back[1]]),
		_mix(glow_color, Color.BLACK, 0.3, fade * 0.9))
	draw_colored_polygon(front, _mix(glow_color, accent_color, 0.4, fade * 0.96))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, tip_y + 6.0), Vector2(half_w * 0.42, lerpf(tip_y, base_y, 0.45)),
		Vector2(0, base_y - 4.0), Vector2(-half_w * 0.42, lerpf(tip_y, base_y, 0.45))
	]), _mix(accent_color, Color.WHITE, 0.6, fade))
	draw_line(Vector2(0, tip_y), Vector2(0, base_y), _c(Color.WHITE, fade * 0.9), 2.0, true)
	# Guard ellipse + pommel orb.
	_ellipse_ring(Vector2(0, base_y + 3.0), half_w * 2.1, half_w * 0.8, _c(accent_color, fade * 0.9), 3.2)
	_draw_orb(Vector2(0, base_y + 12.0), 5.5, glow_color, accent_color, fade)
	_draw_rays(Vector2(0, lerpf(tip_y, base_y, 0.4)), 6, 44.0 * ease_out, glow_color, accent_color, fade * 0.55, _seed + age * 1.4)

func _draw_wing_launch(t: float, ease_out: float, fade: float) -> void:
	# Layered filled feathers fanning out, shaded root-to-tip, flapping.
	var flap: float = sin(age * 13.0) * 0.16 + ease_out * 0.5
	for wing_side in [-1.0, 1.0]:
		var shoulder: Vector2 = Vector2(wing_side * 10.0, -36.0)
		for feather in range(5):
			var v: float = float(feather) / 4.0
			var length: float = lerpf(78.0, 46.0, v) * (0.45 + 0.55 * ease_out)
			var angle: float = lerpf(1.18, -0.42, v) + flap
			var dir_v: Vector2 = Vector2(wing_side * cos(angle), -sin(angle))
			var center: Vector2 = shoulder + dir_v * length * 0.52
			var shade: Color = _mix(Color(0.88, 0.86, 0.78), accent_color, 0.25 + v * 0.65, 1.0)
			_draw_petal(center + Vector2(wing_side * 2.5, 3.5), length * 0.52, dir_v.angle(),
				_mix(shade, Color(0.25, 0.32, 0.38), 0.45, 1.0), shade, fade * 0.85)
			_draw_petal(center, length * 0.52, dir_v.angle(), shade, Color.WHITE, fade * (0.92 - v * 0.22))
		_draw_orb(shoulder, 5.0, glow_color, accent_color, fade)

func _draw_flight_trail(t: float, fade: float) -> void:
	var side: Vector2 = Vector2(-direction.y, direction.x)
	for ribbon_side in [-1.0, 1.0]:
		var points: Array = []
		for i in range(7):
			var v: float = float(i) / 6.0
			points.append(-direction * (4.0 + v * 44.0)
				+ side * ribbon_side * (5.0 + sin(v * 6.0 + age * 15.0) * 3.5)
				+ Vector2(0, -v * 6.0))
		_draw_ribbon(points, 5.5 * (1.0 - 0.4 * t), glow_color, accent_color, fade * 0.85)
	_draw_orb(Vector2.ZERO, 4.0 * (1.0 - 0.4 * t), glow_color, accent_color, fade)

# Debris/sparkles with gravity arcs and ground shadows. Shapes reuse the
# volumetric primitives so even the smallest mote has shading.
func _draw_motes(t: float, fade: float) -> void:
	var ground: Vector2 = _ground_center()
	for mote in motes:
		var vel: Vector2 = mote["vel"]
		var pos: Vector2 = mote["origin"] + vel * age
		var shape: String = str(mote["shape"])
		if shape != "spark" and shape != "smoke":
			pos.y += 150.0 * age * age
		var col: Color = mote["color"]
		var size: float = float(mote["size"]) * (1.0 - 0.25 * t)
		if shape != "spark" and shape != "smoke":
			var height: float = clampf(ground.y - pos.y, 0.0, 90.0)
			var shadow_a: float = fade * 0.30 * (1.0 - height / 110.0)
			_filled_ellipse(Vector2(pos.x, ground.y + 2.0), size * 0.9, size * 0.34,
				Color(0.02, 0.05, 0.06, shadow_a))
		if shape in ["shard", "ember", "orb", "feather"]:
			# Motion streak: elongated gradient tail along the velocity so
			# debris reads as fast glowing matter, not static icons.
			var streak_from: Vector2 = pos - vel * 0.045 - Vector2(0, 300.0 * age * 0.045)
			_feather_line(streak_from, pos, glow_color, col, fade * 0.55, size * 0.55)
		match shape:
			"shard":
				var rot: float = float(mote["rot"]) + float(mote["spin"]) * age
				_draw_shard(pos, size * 1.35, size * 0.5, rot, glow_color, col, fade)
			"petal":
				var sway: float = sin(t * 9.0 + float(mote["phase"])) * 5.0
				_draw_petal(pos + Vector2(sway, 0), size * 1.1,
					float(mote["rot"]) + sway * 0.08, glow_color, col, fade)
			"feather":
				var rock: float = sin(t * 11.0 + float(mote["phase"])) * 0.4
				_draw_petal(pos, size * 1.25, float(mote["rot"]) + rock,
					Color(0.96, 0.94, 0.86), col, fade)
			"ember":
				_draw_orb(pos, size * 0.62, Color(1.0, 0.40, 0.07), col, fade)
			"orb":
				_draw_orb(pos, size * 0.66, glow_color, col, fade)
			"spark":
				_soft_disc(pos, size * 2.0, glow_color, col, fade * 0.55)
				var twinkle: float = 0.65 + 0.35 * sin(age * 24.0 + float(mote["phase"]))
				var r: float = size * twinkle
				draw_colored_polygon(PackedVector2Array([
					pos + Vector2(0, -r), pos + Vector2(r * 0.26, 0),
					pos + Vector2(0, r), pos + Vector2(-r * 0.26, 0)
				]), _c(col, fade))
				draw_colored_polygon(PackedVector2Array([
					pos + Vector2(-r * 0.72, 0), pos + Vector2(0, -r * 0.24),
					pos + Vector2(r * 0.72, 0), pos + Vector2(0, r * 0.24)
				]), _c(col, fade * 0.85))
				draw_circle(pos, 1.3, _c(Color.WHITE, fade))
			"smoke":
				_soft_disc(pos, size * (1.5 + 1.8 * t), col,
					Color(col.r + 0.10, col.g + 0.10, col.b + 0.10), fade * 0.55)
