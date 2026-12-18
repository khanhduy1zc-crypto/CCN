extends Node3D
class_name GuVfx3D

const DURATIONS: Dictionary = {
	"punch": 0.24,
	"punch_2": 0.24,
	"kick": 0.30,
	"moon_muzzle": 0.20,
	"moon_impact": 0.30,
	"moon_trail": 0.16,
	"fire_muzzle": 0.20,
	"fire_impact": 0.34,
	"fire_trail": 0.18,
	"strength_burst": 0.40,
	"jade_activate": 0.38,
	"jade_shatter": 0.34,
	"heal_bloom": 0.50,
	"speed_burst": 0.34,
	"speed_afterimage": 0.26,
	"scout_pulse": 0.58,
	"sword_launch": 0.40,
	"wing_launch": 0.40,
	"flight_trail": 0.24,
	"foot_dust": 0.28,
	"boss_stomp": 0.48
}

# Geometry is shared across repeated casts. Each instance fades independently.
static var _blades: Dictionary[Vector4, ArrayMesh] = {}
static var _halo: GradientTexture2D

var kind: String = "moon_muzzle"
var direction: Vector3 = Vector3.FORWARD
var empowered: bool = false
var age: float = 0.0
var duration: float = 0.25

var _root: Node3D
var _pieces: Array[Dictionary] = []
var _lights: Array[Dictionary] = []

## Spawns a 3D Gu VFX node at `at` under `parent` and returns the instance.
static func spawn(parent: Node, at: Vector3, fx_kind: String, dir: Vector3 = Vector3.FORWARD, is_empowered: bool = false) -> GuVfx3D:
	if parent == null:
		return null
	var fx: GuVfx3D = new()
	parent.add_child(fx)
	fx.configure(at, fx_kind, dir, is_empowered)
	return fx

## Configures the effect type, world position, facing direction, and empowered state.
func configure(at: Vector3, fx_kind: String, dir: Vector3 = Vector3.FORWARD, is_empowered: bool = false) -> void:
	position = at
	kind = fx_kind
	direction = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
	empowered = is_empowered
	age = 0.0
	duration = float(DURATIONS.get(fx_kind, 0.25))
	if empowered and fx_kind in ["punch", "punch_2", "kick"]:
		duration += 0.05
	_clear_visuals()
	_root = Node3D.new()
	add_child(_root)
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z)
	if flat.length_squared() > 0.0001:
		flat = flat.normalized()
		_root.rotation.y = atan2(-flat.x, -flat.z)
	if kind in ["punch", "punch_2", "kick", "moon_muzzle", "fire_muzzle", "moon_trail", "fire_trail"]:
		_root.rotation.x = asin(clampf(direction.y, -1.0, 1.0))
	_build_effect()
	_update_visuals(0.0)

func _clear_visuals() -> void:
	_pieces.clear()
	_lights.clear()
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
		_root = null

func _process(delta: float) -> void:
	age += delta
	if age >= duration:
		queue_free()
		return
	_update_visuals(clampf(age / maxf(duration, 0.001), 0.0, 1.0))

func _update_visuals(t: float) -> void:
	for item in _pieces:
		var node: Node3D = item["node"]
		if not is_instance_valid(node):
			continue
		var delay: float = float(item.get("delay", 0.0))
		if t < delay:
			node.visible = false
			continue
		node.visible = true
		var local_t: float = clampf((t - delay) / maxf(1.0 - delay, 0.001), 0.0, 1.0)
		var ease_out: float = 1.0 - (1.0 - local_t) * (1.0 - local_t)
		var fade: float = (1.0 - local_t * local_t)
		var local_age: float = local_t * duration * (1.0 - delay)
		node.position = item["origin"] + item["vel"] * local_age
		node.rotation = item["base_rot"] + item["spin"] * local_age
		node.scale = (item["start_scale"] as Vector3).lerp(item["end_scale"] as Vector3, ease_out)
		var mat: StandardMaterial3D = item["mat"]
		var base_col: Color = item["color"]
		mat.albedo_color = Color(base_col, base_col.a * fade)
		mat.emission_energy_multiplier = float(item["energy"]) * fade
	for l_entry in _lights:
		var light: OmniLight3D = l_entry["light"]
		if not is_instance_valid(light):
			continue
		var fade_l: float = maxf(0.0, 1.0 - t * t)
		light.light_energy = float(l_entry["energy"]) * fade_l

func _make_mat(color: Color, emission_energy: float = 2.0, unshaded: bool = true) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission = Color(color.r, color.g, color.b)
	mat.emission_energy_multiplier = emission_energy
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if unshaded else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return mat

func _add_piece(mesh: Mesh, color: Color, origin: Vector3, base_rot: Vector3, start_scale: Vector3, end_scale: Vector3, vel: Vector3 = Vector3.ZERO, spin: Vector3 = Vector3.ZERO, energy: float = 2.2, delay: float = 0.0, unshaded: bool = true) -> StandardMaterial3D:
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _make_mat(color, energy, unshaded)
	inst.material_override = mat
	_root.add_child(inst)
	_pieces.append({
		"node": inst,
		"origin": origin,
		"base_rot": base_rot,
		"start_scale": start_scale,
		"end_scale": end_scale,
		"vel": vel,
		"spin": spin,
		"delay": delay,
		"mat": mat,
		"color": color,
		"energy": energy
	})
	return mat

func _add_torus(inner_r: float, outer_r: float, color: Color, origin: Vector3, base_rot: Vector3, start_scale: Vector3, end_scale: Vector3, energy: float = 2.2, delay: float = 0.0) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_r
	mesh.outer_radius = outer_r
	mesh.rings = 40
	mesh.ring_segments = 5
	_add_piece(mesh, color, origin, base_rot, start_scale, end_scale, Vector3.ZERO, Vector3.ZERO, energy, delay)

# A single continuous blade with a diamond cross section stays visible edge-on.
static func crescent_mesh(radius: float, span: float, segments: int, thickness: float) -> ArrayMesh:
	var key := Vector4(radius, span, segments, thickness)
	if _blades.has(key):
		return _blades[key]
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in range(segments + 1):
		var t := float(i) / float(segments)
		var angle := (t - 0.5) * span
		var radial := Vector3(sin(angle), 0.0, -cos(angle))
		var taper := maxf(0.001, sin(PI * t))
		var width := thickness * taper
		var edge := radial * radius
		var ridge := edge - radial * width * 0.38
		vertices.append(edge)
		vertices.append(ridge + Vector3.UP * width * 0.22)
		vertices.append(edge - radial * width)
		vertices.append(ridge - Vector3.UP * width * 0.22)
		for side in range(4):
			var alpha := 0.14 if side == 2 else 1.0
			colors.append(Color(1.0, 1.0, 1.0, alpha * minf(taper * 4.0, 1.0)))
			if i < segments:
				var a := i * 4 + side
				var b := i * 4 + (side + 1) % 4
				indices.append_array(PackedInt32Array([a, b, a + 4, b, b + 4, a + 4]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var blade := ArrayMesh.new()
	blade.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_blades[key] = blade
	return blade

func _add_crescent_arc(radius: float, arc_span: float, segments: int, thickness: float, color: Color, origin: Vector3, tilt_rot: Vector3, start_scale: Vector3, end_scale: Vector3, vel: Vector3 = Vector3.ZERO, spin_y: float = 0.0, energy: float = 2.4) -> void:
	var blade := crescent_mesh(radius, arc_span, segments * 3, thickness * 1.6)
	_add_piece(blade, color, origin, tilt_rot, start_scale, end_scale, vel, Vector3.UP * spin_y, energy)

static func _small_sphere() -> SphereMesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 12
	sphere.rings = 6
	return sphere

func _add_light(color: Color, energy: float, light_range: float, local_pos: Vector3 = Vector3(0.0, 0.8, 0.0)) -> void:
	var light := OmniLight3D.new()
	light.position = local_pos
	light.light_color = Color(color.r, color.g, color.b)
	light.light_energy = energy
	light.omni_range = light_range
	_root.add_child(light)
	_lights.append({"light": light, "energy": energy})

func _build_effect() -> void:
	match kind:
		"punch", "punch_2", "kick":
			_build_melee_arc()
		"moon_muzzle":
			_build_moon_muzzle()
		"moon_impact":
			_build_moon_impact()
		"moon_trail":
			_build_moon_trail()
		"fire_muzzle":
			_build_fire_muzzle()
		"fire_impact":
			_build_fire_impact()
		"fire_trail":
			_build_fire_trail()
		"strength_burst":
			_build_strength_burst()
		"jade_activate":
			_build_jade_activate()
		"jade_shatter":
			_build_jade_shatter()
		"heal_bloom":
			_build_heal_bloom()
		"speed_burst":
			_build_speed_burst()
		"speed_afterimage":
			_build_speed_afterimage()
		"scout_pulse":
			_build_scout_pulse()
		"sword_launch":
			_build_sword_launch()
		"wing_launch":
			_build_wing_launch()
		"flight_trail":
			_build_flight_trail()
		"foot_dust":
			_build_foot_dust()
		"boss_stomp":
			_build_boss_stomp()
		_:
			_build_moon_muzzle()

func _add_halo(at: Vector3, tint: Color, diameter: float) -> void:
	if _halo == null:
		_halo = GradientTexture2D.new()
		_halo.width = 64
		_halo.height = 64
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(1.0, 0.5)
		_halo.gradient = Gradient.new()
		_halo.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * diameter
	var mat := _add_piece(quad, tint, at, Vector3.ZERO, Vector3.ONE * 0.55, Vector3.ONE)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = _halo
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD

# Short crossed glints mark contact while leaving the target readable.
func _add_flash(at: Vector3, tint: Color, reach: float) -> void:
	var ray := _small_sphere()
	ray.radius = 0.055
	ray.height = reach
	for i in range(2):
		var tilt := Vector3(-0.68, 0.0, 0.26 + float(i) * PI * 0.5)
		_add_piece(ray, tint, at, tilt, Vector3.ONE, Vector3.ONE * 0.08, Vector3.ZERO, Vector3.ZERO, 2.6)

func _build_melee_arc() -> void:
	var is_kick: bool = kind == "kick"
	var flip: float = -1.0 if kind == "punch_2" else 1.0
	var base_col: Color = Color(0.98, 0.86, 0.45, 0.90) if is_kick else (Color(0.62, 0.96, 0.95, 0.88) if kind == "punch_2" else Color(0.78, 0.96, 0.86, 0.85))
	var reach_r: float = 1.45 if is_kick else (1.12 if kind == "punch_2" else 0.98)
	var arc_y: float = 0.0 if is_kick else 0.16
	var tilt: Vector3 = Vector3(0.12 if is_kick else 0.25 * flip, 0.0, 0.28 * flip if not is_kick else 0.08)
	_add_crescent_arc(reach_r, 2.2 if is_kick else 1.75, 7, 0.16 if is_kick else 0.12, base_col, Vector3(0.0, arc_y, -0.35), tilt, Vector3.ONE * 0.72, Vector3.ONE * 1.38, Vector3(0.0, 0.0, -1.6), flip * 2.6, 2.4)
	_add_crescent_arc(reach_r * 0.86, 1.85 if is_kick else 1.45, 6, 0.08, Color(0.96, 0.94, 0.82, 0.65), Vector3(0.0, arc_y - 0.06, -0.40), tilt * 0.7, Vector3.ONE * 0.68, Vector3.ONE * 1.32, Vector3(0.0, 0.0, -1.9), flip * 3.1, 2.0)
	_add_torus(0.79, 0.84, Color(base_col.r, base_col.g, base_col.b, 0.32), Vector3(0.0, arc_y * 0.55, -0.65), tilt * 0.5, Vector3.ONE * 0.55, Vector3.ONE * (1.7 if is_kick else 1.3), 1.8)
	for sp_i in range(3):
		var sp_ang: float = lerpf(-0.6, 0.6, float(sp_i) / 2.0)
		var spark := BoxMesh.new()
		spark.size = Vector3(0.05, 0.05, 0.24)
		_add_piece(spark, Color(1.0, 0.94, 0.76, 0.85), Vector3(sin(sp_ang) * 0.4, arc_y, -0.85), Vector3(0.0, -sp_ang, 0.0), Vector3.ONE, Vector3.ONE * 0.25, Vector3(sin(sp_ang) * 1.8, 0.4, -2.6), Vector3.ZERO, 2.6)
	_add_flash(Vector3(0, arc_y, -0.95), Color(1.0, 0.98, 0.82), 0.6)
	_add_light(base_col, 1.8, 3.6, Vector3(0.0, arc_y, -0.8))
	if empowered:
		var bronze := Color(0.86, 0.44, 0.10, 0.82)
		var gold := Color(1.0, 0.74, 0.22, 0.94)
		_add_crescent_arc(reach_r * 1.28, 2.4, 8, 0.22, bronze, Vector3(0.0, arc_y, -0.45), tilt, Vector3.ONE * 0.78, Vector3.ONE * 1.56, Vector3(0.0, 0.0, -2.0), flip * 2.2, 2.8)
		_add_crescent_arc(reach_r * 1.18, 2.15, 7, 0.14, gold, Vector3(0.0, arc_y + 0.05, -0.48), tilt, Vector3.ONE * 0.80, Vector3.ONE * 1.50, Vector3(0.0, 0.0, -2.0), flip * 2.2, 3.2)
		_add_torus(0.97, 1.02, Color(gold, 0.48), Vector3(0.0, 0.25, -0.55), Vector3.ZERO, Vector3.ONE * 0.65, Vector3.ONE * 1.95, 2.5)
		_add_light(gold, 2.6, 4.8, Vector3(0.0, arc_y, -1.0))

func _build_moon_muzzle() -> void:
	var cyan := Color(0.45, 0.92, 0.99, 0.90)
	var ice := Color(0.92, 1.0, 1.0, 0.95)
	_add_crescent_arc(0.55, 2.1, 6, 0.11, cyan, Vector3(0.0, 0.0, -0.15), Vector3.ZERO, Vector3.ONE * 0.65, Vector3.ONE * 1.55, Vector3(0.0, 0.0, -1.8), 0.0, 2.8)
	var core := _small_sphere()
	core.radius = 0.22
	core.height = 0.44
	_add_piece(core, ice, Vector3(0.0, 0.0, -0.1), Vector3.ZERO, Vector3.ONE, Vector3.ONE * 0.25, Vector3.ZERO, Vector3.ZERO, 3.2)
	for i in range(4):
		var a: float = lerpf(-0.75, 0.75, float(i) / 3.0)
		var mote := _small_sphere()
		mote.radius = 0.06
		mote.height = 0.12
		var v := Vector3(sin(a), randf_range(-0.25, 0.35), -cos(a)) * randf_range(2.2, 3.8)
		_add_piece(mote, cyan, Vector3(0.0, 0.0, -0.1), Vector3.ZERO, Vector3.ONE, Vector3.ONE * 0.3, v, Vector3.ZERO, 2.5)
	_add_light(cyan, 1.8, 3.5, Vector3(0.0, 0.1, -0.2))

func _build_moon_impact() -> void:
	var cyan := Color(0.48, 0.93, 0.99, 0.92)
	var ice := Color(0.94, 1.0, 1.0, 0.96)
	_add_torus(0.52, 0.56, Color(cyan, 0.6), Vector3.ZERO, Vector3.ZERO, Vector3.ONE * 0.4, Vector3.ONE * 2.4, 2.8)
	_add_halo(Vector3.ZERO, Color(cyan, 0.55), 2.0)
	_add_flash(Vector3.ZERO, ice, 1.6)
	for side in [-1.0, 1.0]:
		var tilt := Vector3(0.18, side * PI * 0.5, 0.0)
		_add_crescent_arc(0.70, 2.4, 6, 0.12, ice, Vector3.ZERO, tilt, Vector3.ONE * 0.6, Vector3.ONE * 1.65, Vector3.ZERO, 3.5, 3.0)
	var shard := _small_sphere()
	shard.radius = 0.045
	shard.height = 0.44
	for i in range(6):
		var a: float = float(i) * (TAU / 6.0) + randf_range(-0.2, 0.2)
		var vel := Vector3(cos(a), randf_range(0.15, 0.55), sin(a)) * randf_range(2.8, 4.8)
		var col: Color = ice if i % 2 == 0 else cyan
		_add_piece(shard, col, Vector3(cos(a), 0.0, sin(a)) * 0.15, Vector3(PI * 0.5, PI * 0.5 - a, 0.0), Vector3.ONE, Vector3.ONE * 0.3, vel, Vector3(randf_range(-5, 5), randf_range(-5, 5), 0.0), 2.8)
	_add_light(cyan, 2.5, 4.8, Vector3(0.0, 0.2, 0.0))

func _build_moon_trail() -> void:
	var cyan := Color(0.45, 0.90, 0.98, 0.45)
	_add_crescent_arc(0.36, 1.8, 5, 0.07, cyan, Vector3.ZERO, Vector3.ZERO, Vector3.ONE * 0.9, Vector3.ONE * 0.45, Vector3(0.0, 0.0, 0.8), 0.0, 2.0)

func _build_fire_muzzle() -> void:
	var orange := Color(1.0, 0.52, 0.12, 0.34)
	var gold := Color(1.0, 0.92, 0.50, 0.96)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.26
	cone.height = 0.90
	cone.radial_segments = 10
	_add_piece(cone, orange, Vector3(0.0, 0.0, -0.45), Vector3(-PI * 0.5, 0.0, 0.0), Vector3.ONE * 0.8, Vector3(0.55, 1.35, 0.55), Vector3(0.0, 0.0, -1.2), Vector3.ZERO, 2.8)
	var inner := CylinderMesh.new()
	inner.top_radius = 0.0
	inner.bottom_radius = 0.14
	inner.height = 0.60
	inner.radial_segments = 8
	_add_piece(inner, gold, Vector3(0.0, 0.0, -0.35), Vector3(-PI * 0.5, 0.0, 0.0), Vector3.ONE * 0.9, Vector3(0.45, 1.25, 0.45), Vector3(0.0, 0.0, -1.4), Vector3.ZERO, 3.4)
	_add_light(orange, 2.0, 4.0, Vector3(0.0, 0.1, -0.3))

func _build_fire_impact() -> void:
	var red_orange := Color(0.96, 0.28, 0.08, 0.86)
	var gold := Color(1.0, 0.78, 0.24, 0.95)
	_add_halo(Vector3.ZERO, Color(1.0, 0.34, 0.07, 0.95), 2.8)
	_add_flash(Vector3.ZERO, Color(1, 0.96, 0.65), 2.0)
	_add_torus(0.52, 0.56, Color(gold, 0.65), Vector3.ZERO, Vector3.ZERO, Vector3.ONE * 0.45, Vector3.ONE * 2.3, 2.6)
	var ember := _small_sphere()
	ember.radius = 0.075
	ember.height = 0.55
	for i in range(8):
		var a: float = float(i) * (TAU / 8.0) + randf_range(-0.22, 0.22)
		var radial := Vector3(cos(a), 0.0, sin(a))
		var vel := radial * randf_range(2.4, 4.8) + Vector3.UP * randf_range(1.8, 4.4)
		var tilt := Vector3(vel.angle_to(Vector3.UP), PI * 0.5 - a, 0)
		_add_piece(ember, gold if i % 2 == 0 else red_orange, radial * 0.16, tilt, Vector3.ONE, Vector3.ONE * 0.2, vel, Vector3.ZERO, 3.0)
	_add_light(gold, 3.2, 5.5, Vector3(0.0, 0.25, 0.0))

func _build_fire_trail() -> void:
	var orange := Color(0.98, 0.42, 0.12, 0.78)
	var gold := Color(1.0, 0.82, 0.30, 0.88)
	for i in range(2):
		var ember := _small_sphere()
		ember.radius = 0.09 if i == 0 else 0.055
		ember.height = ember.radius * 2.0
		_add_piece(ember, orange if i == 0 else gold, Vector3(randf_range(-0.08, 0.08), 0.0, 0.08 * float(i)), Vector3.ZERO, Vector3.ONE, Vector3.ONE * 0.25, Vector3(randf_range(-0.3, 0.3), randf_range(0.7, 1.4), 0.6), Vector3.ZERO, 2.6)

func _build_strength_burst() -> void:
	var bronze := Color(0.88, 0.46, 0.12, 0.88)
	var gold := Color(1.0, 0.82, 0.28, 0.94)
	_add_torus(0.55, 0.72, bronze, Vector3(0.0, 0.12, 0.0), Vector3.ZERO, Vector3.ONE * 0.45, Vector3.ONE * 2.6, 2.5)
	_add_torus(0.38, 0.50, gold, Vector3(0.0, 0.30, 0.0), Vector3.ZERO, Vector3.ONE * 0.45, Vector3.ONE * 2.1, 2.9)
	for i in range(8):
		var a: float = float(i) * (TAU / 8.0)
		var pillar := BoxMesh.new()
		pillar.size = Vector3(0.09, 0.85, 0.09)
		var orig := Vector3(cos(a) * 0.65, 0.35, sin(a) * 0.65)
		var vel := Vector3(cos(a) * 0.6, randf_range(2.6, 4.2), sin(a) * 0.6)
		_add_piece(pillar, gold if i % 2 == 0 else bronze, orig, Vector3.ZERO, Vector3.ONE, Vector3(0.4, 1.5, 0.4), vel, Vector3.ZERO, 2.8)
	_add_light(gold, 2.5, 5.0, Vector3(0.0, 0.9, 0.0))

func _build_jade_activate() -> void:
	var jade := Color(0.42, 0.98, 0.74, 0.90)
	var mist := Color(0.80, 1.0, 0.92, 0.55)
	_add_torus(0.72, 0.86, jade, Vector3(0.0, 0.95, 0.0), Vector3.ZERO, Vector3.ONE * 0.5, Vector3.ONE * 1.65, 2.5)
	_add_torus(0.62, 0.72, mist, Vector3(0.0, 1.35, 0.0), Vector3(0.35, 0.0, 0.25), Vector3.ONE * 0.55, Vector3.ONE * 1.5, 2.4, 0.08)
	var shell := CylinderMesh.new()
	shell.top_radius = 0.75
	shell.bottom_radius = 0.88
	shell.height = 1.9
	shell.radial_segments = 6
	_add_piece(shell, Color(0.35, 0.94, 0.72, 0.24), Vector3(0.0, 0.95, 0.0), Vector3.ZERO, Vector3.ONE * 0.7, Vector3.ONE * 1.15, Vector3.ZERO, Vector3(0.0, 2.4, 0.0), 1.8)
	for i in range(6):
		var a: float = float(i) * (TAU / 6.0)
		var crystal := BoxMesh.new()
		crystal.size = Vector3(0.11, 0.28, 0.11)
		_add_piece(crystal, jade, Vector3(cos(a) * 0.85, 0.95, sin(a) * 0.85), Vector3(0.0, -a, 0.2), Vector3.ONE, Vector3.ONE * 0.4, Vector3(0.0, 1.2, 0.0), Vector3(0.0, 3.0, 0.0), 2.8)
	_add_light(jade, 2.2, 4.5, Vector3(0.0, 1.0, 0.0))

func _build_jade_shatter() -> void:
	var jade := Color(0.46, 0.98, 0.76, 0.92)
	var deep_jade := Color(0.24, 0.84, 0.58, 0.86)
	_add_torus(0.65, 0.80, jade, Vector3(0.0, 0.95, 0.0), Vector3.ZERO, Vector3.ONE * 0.7, Vector3.ONE * 2.1, 2.5)
	for i in range(8):
		var a: float = float(i) * (TAU / 8.0) + randf_range(-0.15, 0.15)
		var shard := BoxMesh.new()
		shard.size = Vector3(0.14, 0.28, 0.06)
		var vel := Vector3(cos(a) * randf_range(2.4, 4.2), randf_range(0.5, 2.2), sin(a) * randf_range(2.4, 4.2))
		_add_piece(shard, jade if i % 2 == 0 else deep_jade, Vector3(cos(a) * 0.5, 0.95, sin(a) * 0.5), Vector3(randf(), a, randf()), Vector3.ONE, Vector3.ONE * 0.35, vel, Vector3(5.0, -4.0, 6.0), 2.8)
	_add_light(jade, 2.4, 4.5, Vector3(0.0, 1.0, 0.0))

func _build_heal_bloom() -> void:
	var green := Color(0.40, 0.96, 0.62, 0.88)
	var gold := Color(0.96, 0.88, 0.42, 0.90)
	_add_torus(0.55, 0.68, green, Vector3(0.0, 0.18, 0.0), Vector3.ZERO, Vector3.ONE * 0.45, Vector3.ONE * 2.2, 2.3)
	_add_torus(0.42, 0.52, gold, Vector3(0.0, 0.55, 0.0), Vector3.ZERO, Vector3.ONE * 0.45, Vector3.ONE * 1.9, 2.4, 0.12)
	for i in range(8):
		var a: float = float(i) * (TAU / 8.0)
		var petal := BoxMesh.new()
		petal.size = Vector3(0.12, 0.22, 0.04)
		var orig := Vector3(cos(a) * randf_range(0.35, 0.85), 0.25, sin(a) * randf_range(0.35, 0.85))
		var vel := Vector3(cos(a) * 0.45, randf_range(1.8, 3.0), sin(a) * 0.45)
		_add_piece(petal, green if i % 2 == 0 else gold, orig, Vector3(0.3, -a, 0.0), Vector3.ONE, Vector3.ONE * 0.45, vel, Vector3(0.0, 3.5, 1.5), 2.5)
	_add_light(green, 2.0, 4.5, Vector3(0.0, 0.9, 0.0))

func _build_speed_burst() -> void:
	var sky := Color(0.48, 0.84, 1.0, 0.90)
	var violet := Color(0.68, 0.54, 0.98, 0.84)
	_add_torus(0.55, 0.68, sky, Vector3(0.0, 0.18, 0.0), Vector3.ZERO, Vector3.ONE * 0.5, Vector3.ONE * 2.3, 2.4)
	_add_torus(0.40, 0.50, violet, Vector3(0.0, 0.65, 0.0), Vector3(0.25, 0.0, 0.0), Vector3.ONE * 0.5, Vector3.ONE * 1.8, 2.4)
	for i in range(7):
		var lateral: float = lerpf(-0.7, 0.7, float(i) / 6.0)
		var streak := BoxMesh.new()
		streak.size = Vector3(0.06, 0.06, randf_range(0.65, 1.15))
		_add_piece(streak, sky if i % 2 == 0 else violet, Vector3(lateral, randf_range(0.4, 1.4), 0.0), Vector3.ZERO, Vector3.ONE, Vector3(0.4, 0.4, 1.4), Vector3(0.0, 0.0, randf_range(3.5, 5.5)), Vector3.ZERO, 2.6)
	_add_light(sky, 1.8, 4.0, Vector3(0.0, 0.8, 0.0))

func _build_speed_afterimage() -> void:
	var sky := Color(0.44, 0.80, 0.98, 0.42)
	var violet := Color(0.66, 0.58, 1.0, 0.58)
	# The controller supplies the backward direction for movement trails.
	for side in [-1.0, 1.0]:
		var at := Vector3(side * 0.31, 0.25, -0.2)
		var tilt := Vector3(0.04, side * PI * 0.5, side * 0.52)
		var tint := sky if side < 0 else violet
		_add_crescent_arc(0.46, 2.8, 6, 0.09, tint, at, tilt, Vector3(0.85, 1.0, 0.68), Vector3(1.4, 0.5, 0.4), Vector3(0, 0.5, -1.7))

func _build_scout_pulse() -> void:
	var emerald := Color(0.36, 0.96, 0.64, 0.88)
	var pale := Color(0.72, 1.0, 0.84, 0.72)
	_add_torus(0.85, 0.96, emerald, Vector3(0.0, 0.25, 0.0), Vector3.ZERO, Vector3.ONE * 0.6, Vector3.ONE * 7.8, 2.6)
	_add_torus(0.85, 0.93, pale, Vector3(0.0, 0.35, 0.0), Vector3.ZERO, Vector3.ONE * 0.5, Vector3.ONE * 6.0, 2.2, 0.10)
	for i in range(4):
		var a: float = float(i) * (TAU * 0.25)
		var tick := BoxMesh.new()
		tick.size = Vector3(0.14, 0.14, 0.45)
		_add_piece(tick, pale, Vector3(cos(a) * 0.8, 0.4, sin(a) * 0.8), Vector3(0.0, -a, 0.0), Vector3.ONE, Vector3.ONE * 1.4, Vector3(cos(a), 0.0, sin(a)) * 8.5, Vector3.ZERO, 2.6)
	_add_light(emerald, 2.4, 6.0, Vector3(0.0, 1.0, 0.0))

func _build_sword_launch() -> void:
	var cyan := Color(0.68, 0.95, 1.0, 0.92)
	var core := Color(0.96, 1.0, 1.0, 0.96)
	_add_torus(0.50, 0.62, cyan, Vector3(0.0, 0.15, 0.0), Vector3.ZERO, Vector3.ONE * 0.45, Vector3.ONE * 2.2, 2.6)
	var blade := BoxMesh.new()
	blade.size = Vector3(0.14, 1.65, 0.05)
	_add_piece(blade, core, Vector3(0.0, 0.9, 0.0), Vector3.ZERO, Vector3.ONE * 0.7, Vector3(0.45, 1.45, 0.45), Vector3(0.0, 2.6, 0.0), Vector3(0.0, 4.0, 0.0), 3.0)
	for i in range(4):
		var a: float = float(i) * (TAU / 4.0) + 0.4
		var shard := BoxMesh.new()
		shard.size = Vector3(0.08, 0.32, 0.08)
		_add_piece(shard, cyan, Vector3(cos(a) * 0.55, 0.4, sin(a) * 0.55), Vector3.ZERO, Vector3.ONE, Vector3.ONE * 0.4, Vector3(cos(a) * 1.0, randf_range(2.2, 3.6), sin(a) * 1.0), Vector3.ZERO, 2.6)
	_add_light(cyan, 2.2, 4.5, Vector3(0.0, 1.0, 0.0))

func _build_wing_launch() -> void:
	var white := Color(0.94, 0.96, 0.90, 0.88)
	var sky := Color(0.76, 0.92, 0.96, 0.80)
	_add_torus(0.55, 0.68, white, Vector3(0.0, 0.22, 0.0), Vector3.ZERO, Vector3.ONE * 0.45, Vector3.ONE * 2.4, 2.2)
	_add_torus(0.40, 0.50, sky, Vector3(0.0, 0.65, 0.0), Vector3.ZERO, Vector3.ONE * 0.45, Vector3.ONE * 1.85, 2.2)
	for i in range(6):
		var a: float = float(i) * (TAU / 6.0)
		var feather := BoxMesh.new()
		feather.size = Vector3(0.10, 0.03, 0.34)
		_add_piece(feather, white if i % 2 == 0 else sky, Vector3(cos(a) * 0.45, 0.85, sin(a) * 0.45), Vector3(0.25, -a, 0.0), Vector3.ONE, Vector3.ONE * 0.5, Vector3(cos(a) * 2.2, randf_range(0.6, 1.8), sin(a) * 2.2), Vector3(1.5, 2.0, 1.5), 2.0)

func _build_flight_trail() -> void:
	var trail := Color(0.84, 0.96, 0.98, 0.62)
	for i in range(2):
		var side_x: float = -0.25 if i == 0 else 0.25
		var mote := _small_sphere()
		mote.radius = 0.08
		mote.height = 0.16
		_add_piece(mote, trail, Vector3(side_x, 0.0, 0.0), Vector3.ZERO, Vector3.ONE, Vector3.ONE * 0.3, Vector3(0.0, 0.35, -1.4), Vector3.ZERO, 1.8)

func _build_foot_dust() -> void:
	var dust_col := Color(0.78, 0.74, 0.62, 0.44)
	for i in range(3):
		var puff := _small_sphere()
		puff.radius = randf_range(0.11, 0.17)
		puff.height = puff.radius * 1.5
		var orig := Vector3(randf_range(-0.22, 0.22), 0.08, randf_range(-0.15, 0.15))
		var vel := Vector3(randf_range(-0.45, 0.45), randf_range(0.45, 0.95), randf_range(0.5, 1.1))
		_add_piece(puff, dust_col, orig, Vector3.ZERO, Vector3.ONE * 0.7, Vector3.ONE * 1.8, vel, Vector3.ZERO, 0.25, 0.0, false)

func _build_boss_stomp() -> void:
	var crimson := Color(0.95, 0.34, 0.16, 0.90)
	var amber := Color(1.0, 0.72, 0.24, 0.94)
	_add_torus(0.75, 0.96, crimson, Vector3(0.0, 0.16, 0.0), Vector3.ZERO, Vector3.ONE * 0.5, Vector3.ONE * 4.2, 2.8)
	_add_torus(0.55, 0.70, amber, Vector3(0.0, 0.28, 0.0), Vector3.ZERO, Vector3.ONE * 0.45, Vector3.ONE * 3.2, 3.0, 0.05)
	for i in range(10):
		var a: float = float(i) * (TAU / 10.0) + randf_range(-0.15, 0.15)
		var chunk := BoxMesh.new()
		chunk.size = Vector3(0.22, 0.42, 0.22)
		var orig := Vector3(cos(a) * 0.75, 0.15, sin(a) * 0.75)
		var vel := Vector3(cos(a) * randf_range(2.2, 4.5), randf_range(2.4, 4.4), sin(a) * randf_range(2.2, 4.5))
		_add_piece(chunk, amber if i % 2 == 0 else crimson, orig, Vector3(randf(), a, randf()), Vector3.ONE, Vector3.ONE * 0.35, vel, Vector3(4.0, 3.0, 5.0), 2.5)
	_add_light(amber, 3.4, 7.0, Vector3(0.0, 0.9, 0.0))
