extends Node3D
class_name GuVfx3D

const DURATIONS: Dictionary = {
	"punch": 0.24,
	"punch_2": 0.24,
	"kick": 0.30,
	"melee_contact": 0.15,
	"moon_muzzle": 0.20,
	"moon_impact": 0.30,
	"moon_trail": 0.16,
	"fire_muzzle": 0.20,
	"fire_impact": 0.34,
	"fire_trail": 0.18,
	"moon_fizzle": 0.15,
	"fire_fizzle": 0.15,
	"strength_burst": 0.40,
	"blood_bloom": 0.46,
	"jade_activate": 0.38,
	"jade_shatter": 0.34,
	"heal_bloom": 0.50,
	"essence_bloom": 0.50,
	"speed_burst": 0.34,
	"speed_afterimage": 0.26,
	"scout_pulse": 0.58,
	"sword_launch": 0.40,
	"wing_launch": 0.40,
	"flight_trail": 0.24,
	"wing_trail": 0.24,
	"flight_land": 0.32,
	"foot_dust": 0.28,
	"boss_stomp": 0.48,
	"khai_khieu": 1.15,
	"cultivation_aura": 0.85,
	"song_nguyet_cast": 0.34
}

# Hard caps so stacked casts stay smooth: trail-class effects are dropped
# first, impacts and self-casts always show. Flash lights share the
# four-light budget in _add_light (projectile lights join the same group).
const MAX_LIVE_EFFECTS: int = 40
const TRAIL_KINDS: Array[String] = ["moon_trail", "fire_trail", "flight_trail", "wing_trail", "speed_afterimage", "foot_dust"]
const NO_GROUND: float = -9999.0

# Geometry is shared across repeated casts. Each instance fades independently.
static var _blades: Dictionary[Vector4, ArrayMesh] = {}
static var _facet: SphereMesh
static var _rays: ArrayMesh
static var _rings: Dictionary[Vector2, TorusMesh] = {}
static var _halo: GradientTexture2D

var kind: String = "moon_muzzle"
var direction: Vector3 = Vector3.FORWARD
var empowered: bool = false
var ground_y: float = NO_GROUND
var age: float = 0.0
var duration: float = 0.25

var _root: Node3D
var _pieces: Array[Dictionary] = []
var _lights: Array[Dictionary] = []

## Spawns a 3D Gu VFX node at `at` under `parent` and returns the instance.
static func spawn(parent: Node, at: Vector3, fx_kind: String, dir: Vector3 = Vector3.FORWARD, is_empowered: bool = false, ground_height: float = NO_GROUND) -> GuVfx3D:
	if parent == null:
		return null
	if fx_kind in TRAIL_KINDS and parent.is_inside_tree() and parent.get_tree().get_node_count_in_group(&"gu_vfx") >= MAX_LIVE_EFFECTS:
		return null
	var fx: GuVfx3D = new()
	parent.add_child(fx)
	fx.add_to_group(&"gu_vfx")
	fx.configure(at, fx_kind, dir, is_empowered, ground_height)
	return fx

## Configures the effect type, world position, facing direction, and empowered state.
func configure(at: Vector3, fx_kind: String, dir: Vector3 = Vector3.FORWARD, is_empowered: bool = false, ground_height: float = NO_GROUND) -> void:
	position = at
	kind = fx_kind
	ground_y = ground_height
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
	if kind in ["punch", "punch_2", "kick", "melee_contact", "moon_muzzle", "fire_muzzle", "moon_trail", "fire_trail", "flight_trail", "wing_trail"]:
		_root.rotation.x = asin(clampf(direction.y, -1.0, 1.0))
	# Self casts arrive at the torso. Their geometry is measured from the feet.
	if kind in ["speed_burst", "jade_activate", "jade_shatter", "strength_burst", "sword_launch", "wing_launch", "khai_khieu", "cultivation_aura"]:
		_root.position.y = -0.78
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
	var key := Vector2(inner_r, outer_r)
	if not _rings.has(key):
		var mesh := TorusMesh.new()
		mesh.inner_radius = inner_r
		mesh.outer_radius = outer_r
		mesh.rings = 40
		mesh.ring_segments = 5
		_rings[key] = mesh
	_add_piece(_rings[key], color, origin, base_rot, start_scale, end_scale, Vector3.ZERO, Vector3.ZERO, energy, delay)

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
	# Keep the emissive geometry on every cast, but share a scene-wide
	# budget for the short flashes that illuminate nearby objects.
	if is_inside_tree() and get_tree().get_node_count_in_group(&"gu_flash") >= 4:
		return
	var light := OmniLight3D.new()
	light.add_to_group(&"gu_flash")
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
		"melee_contact":
			_build_melee_contact()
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
		"moon_fizzle", "fire_fizzle":
			_build_fizzle()
		"blood_bloom":
			_build_blood_bloom()
		"strength_burst":
			_build_strength_burst()
		"jade_activate":
			_build_jade_activate()
		"jade_shatter":
			_build_jade_shatter()
		"heal_bloom":
			_build_heal_bloom()
		"essence_bloom":
			_build_essence_bloom()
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
		"flight_trail", "wing_trail":
			_build_flight_trail()
		"flight_land":
			_build_landing()
		"foot_dust":
			_build_foot_dust()
		"boss_stomp":
			_build_boss_stomp()
		"khai_khieu":
			_build_khai_khieu()
		"cultivation_aura":
			_build_cultivation_aura()
		"song_nguyet_cast":
			_build_song_nguyet_cast()
		_:
			_build_moon_muzzle()

func _add_halo(at: Vector3, tint: Color, diameter: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * diameter
	var mat := _add_piece(quad, tint, at, Vector3.ZERO, Vector3.ONE * 0.55, Vector3.ONE)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = halo_texture()
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD

static func halo_texture() -> GradientTexture2D:
	if _halo == null:
		_halo = GradientTexture2D.new()
		_halo.width = 64
		_halo.height = 64
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(1.0, 0.5)
		_halo.gradient = Gradient.new()
		_halo.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	return _halo

# Expanding ring + soft glow disc projected on the terrain under an impact,
# so a hit reads at gameplay camera height even when it lands mid-body.
func _add_ground_ring(color: Color, reach: float) -> void:
	if ground_y <= NO_GROUND + 1.0:
		return
	var local_y: float = ground_y - position.y + 0.07 - _root.position.y
	_add_torus(0.46, 0.52, Color(color, 0.80), Vector3(0.0, local_y, 0.0), Vector3.ZERO, Vector3.ONE * 0.35, Vector3(reach, 1.0, reach), 2.4, 0.05)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * reach * 1.15
	var mat := _add_piece(quad, Color(color, 0.34), Vector3(0.0, local_y + 0.012, 0.0), Vector3(-PI * 0.5, 0.0, 0.0), Vector3.ONE * 0.4, Vector3.ONE, Vector3.ZERO, Vector3.ZERO, 1.6, 0.05)
	mat.albedo_texture = halo_texture()
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD

# Short crossed glints mark contact while leaving the target readable.
func _add_flash(at: Vector3, tint: Color, reach: float) -> void:
	var ray := _small_sphere()
	ray.radius = 0.055
	ray.height = reach
	for i in range(2):
		var tilt := Vector3(-0.68, 0.0, 0.26 + float(i) * PI * 0.5)
		_add_piece(ray, tint, at, tilt, Vector3.ONE, Vector3.ONE * 0.08, Vector3.ZERO, Vector3.ZERO, 2.6)

# Unit octahedron. Scale the long axis to form glints, leaves, or crystal faces.
static func facet_mesh() -> SphereMesh:
	if _facet == null:
		_facet = SphereMesh.new()
		_facet.radial_segments = 4
		_facet.rings = 1
	return _facet

# Delayed four-point sparkle: pops in after the main burst and shrinks
# away, so trails and auras twinkle instead of only fading. Two thin
# facets, no light, counted in the same live-effect cap as everything else.
func _add_twinkle(at: Vector3, tint: Color, reach: float, delay: float, vel: Vector3 = Vector3.ZERO) -> void:
	var size := Vector3(0.045, reach, 0.045)
	_add_piece(facet_mesh(), tint, at, Vector3(-0.55, 0.0, 0.35), size, size * 0.08, vel, Vector3.ZERO, 3.0, delay)
	_add_piece(facet_mesh(), tint, at, Vector3(-0.55, 0.0, 0.35 + PI * 0.5), size * 0.72, size * 0.06, vel, Vector3.ZERO, 3.0, delay)

func _build_melee_contact() -> void:
	var tint := Color("ffad37") if empowered else Color("98f9ef")
	for i in range(5):
		var angle := TAU * i / 5.0
		var dir := Vector3(cos(angle), sin(angle), -0.65).normalized()
		var rot := Vector3(0, 0, angle - PI * 0.5)
		var size := Vector3(0.13, 0.67 if empowered else 0.53, 0.13)
		var color := Color("fff6ce") if i % 2 == 0 else tint
		_add_piece(facet_mesh(), color, dir * 0.18, rot, size, size * 0.12, dir * 3.8)

func _build_melee_arc() -> void:
	var kick := kind == "kick"
	var flip := -1.0 if kind == "punch_2" else 1.0
	var tint := Color("ffcb61") if kick else Color("86f5ec")
	if empowered:
		tint = Color("ff8e28")
	var radius := 1.20 if kick else 0.98
	var span := 2.35 if kick else 1.85
	var width := 0.20 if empowered else 0.14
	var tilt := Vector3(0.08, -flip * 0.57, flip * (0.14 if kick else 0.4))
	var origin := Vector3(0, 0, 0.16)
	var vel := Vector3.FORWARD * 0.58
	var spin := flip * 1.25 / duration
	_add_crescent_arc(radius, span, 8, width, Color(tint, 0.62), origin, tilt, Vector3.ONE * 0.74, Vector3.ONE * 1.14, vel, spin)
	_add_crescent_arc(radius + 0.02, span * 0.92, 8, 0.036, Color(1, 1, 0.9, 0.78), origin, tilt, Vector3.ONE * 0.74, Vector3.ONE * 1.14, vel, spin)
	if empowered:
		_add_crescent_arc(radius * 0.7, span, 7, 0.09, Color(1, 0.8, 0.22, 0.58), origin, tilt, Vector3.ONE * 0.74, Vector3.ONE * 1.14, vel, spin * 0.85)
		_add_light(tint, 1.5, 3.6, Vector3.FORWARD * 0.75)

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
	_add_halo(Vector3(0.0, 0.0, -0.12), Color(cyan, 0.46), 1.85)
	_add_twinkle(Vector3(0.42, 0.30, -0.25), ice, 0.62, 0.30, Vector3(0.8, 0.7, -1.2))
	_add_twinkle(Vector3(-0.45, -0.22, -0.20), Color(1.0, 0.88, 0.55, 0.95), 0.52, 0.52, Vector3(-0.9, 0.4, -1.0))
	var ring_col := Color(1.0, 0.84, 0.42, 0.85) if empowered else Color(ice, 0.55)
	_add_torus(0.30, 0.345, ring_col, Vector3(0.0, 0.0, -0.18), Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE * 0.55, Vector3.ONE * 1.9, 2.6)
	_add_light(cyan, 1.8, 3.5, Vector3(0.0, 0.1, -0.2))

# Twelve tapered rays, one shared surface. A clear center keeps the target visible.
static func _burst_mesh() -> ArrayMesh:
	if _rays != null:
		return _rays
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	for i in 12:
		var a := TAU * i / 12.0
		var radial := Vector3(cos(a), 0, sin(a))
		var tangent := Vector3(-radial.z, 0, radial.x)
		var edge := radial * 0.32
		var tip := radial * (1.0 if i % 3 == 0 else 0.66) + Vector3.UP * (0.16 if i % 2 else 0.0)
		vertices.append(edge - tangent * 0.054)
		vertices.append(edge + tangent * 0.054)
		vertices.append(tip)
		colors.append(Color.WHITE)
		colors.append(Color.WHITE)
		colors.append(Color(1, 1, 1, 0.10))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	_rays = ArrayMesh.new()
	_rays.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _rays

func _build_fizzle() -> void:
	# Hard scenery stops the projectile with a few cool fragments or hot cinders.
	var tint := Color("80d5f7ae") if kind == "moon_fizzle" else Color("ff9d44bd")
	for i in 3:
		var side := float(i - 1)
		var size := Vector3(0.07, 0.38, 0.07)
		var velocity := Vector3(side * 2.1, 2.7 - absf(side), 1.55)
		_add_piece(facet_mesh(), tint, Vector3.ZERO, Vector3(0.65, 0, -side * 0.9), size, size * 0.12, velocity)

func _build_moon_impact() -> void:
	var cyan := Color(0.12, 0.71, 1, 0.92)
	var ice := Color(1.0, 0.88, 0.52, 0.96) if empowered else Color(0.94, 1.0, 1.0, 0.96)
	_add_ground_ring(cyan, 2.65)
	_add_torus(0.514, 0.56, Color(cyan, 0.78), Vector3.ZERO, Vector3.ZERO, Vector3.ONE * 0.4, Vector3.ONE * 3.2, 2.8, 0.13)
	_add_halo(Vector3.ZERO, Color(cyan, 0.64), 3.0)
	_add_flash(Vector3.ZERO, ice, 2.1)
	_add_piece(_burst_mesh(), cyan, Vector3.ZERO, Vector3(0, 0.24, 0), Vector3.ONE * 0.6, Vector3.ONE * 2.55)
	for side in [-1.0, 1.0]:
		var tilt := Vector3(0.42, side * PI * 0.5, side * 0.40)
		_add_crescent_arc(0.90, 2.5, 7, 0.20, ice, Vector3.ZERO, tilt, Vector3.ONE * 0.6, Vector3.ONE * 1.93, Vector3.ZERO, 5.2, 3.0)
	var shard := Vector3(0.12, 0.62, 0.12)
	for i in range(5):
		var a: float = float(i) * (TAU / 5.0) + randf_range(-0.2, 0.2)
		var vel := Vector3(cos(a), randf_range(0.15, 0.55), sin(a)) * randf_range(2.8, 4.8)
		var col: Color = ice if i % 2 == 0 else cyan
		_add_piece(facet_mesh(), col, Vector3(cos(a), 0.0, sin(a)) * 0.15, Vector3(PI * 0.5, PI * 0.5 - a, 0.0), shard, shard * 0.3, vel, Vector3(randf_range(-5, 5), randf_range(-5, 5), 0.0), 2.8)
	for i in range(6):
		var ta: float = TAU * float(i) / 6.0 + 0.35
		var tpos := Vector3(cos(ta) * 1.25, 0.35 + float(i % 3) * 0.30, sin(ta) * 1.25)
		_add_twinkle(tpos, ice if i % 2 == 0 else Color(cyan, 0.95), 0.78, 0.34 + float(i % 3) * 0.16, Vector3(cos(ta) * 0.7, 0.9, sin(ta) * 0.7))
	_add_light(cyan, 2.5, 4.8, Vector3(0.0, 0.2, 0.0))

func _build_moon_trail() -> void:
	var cyan := Color(0.12, 0.80, 1.0, 0.74)
	_add_crescent_arc(0.76, 2.5, 6, 0.15, cyan, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, Vector3.ONE * 0.58, Vector3.BACK * 0.8)
	_add_halo(Vector3.ZERO, Color(cyan, 0.40), 1.80)
	_add_twinkle(Vector3(0.38, 0.28, 0.35), Color(0.92, 1.0, 1.0, 0.95), 0.66, 0.32, Vector3(0.5, 0.8, 1.4))
	_add_twinkle(Vector3(-0.42, -0.18, 0.45), Color(1.0, 0.88, 0.55, 0.92) if empowered else Color(0.70, 0.95, 1.0, 0.92), 0.56, 0.58, Vector3(-0.6, 0.6, 1.5))
	if empowered:
		var streak := Vector3(0.055, 1.5, 0.055)
		_add_piece(facet_mesh(), Color(1.0, 0.86, 0.46, 0.80), Vector3(0.0, 0.0, 0.42), Vector3(PI * 0.5, 0.0, 0.0), streak, streak * 0.15, Vector3(0.0, 0.35, 1.6), Vector3.ZERO, 2.8)
	for i in range(2):
		var mote := _small_sphere()
		mote.radius = 0.062
		mote.height = 0.124
		var side := float(i * 2 - 1)
		_add_piece(mote, Color(0.75, 0.96, 1.0, 0.85), Vector3(side * 0.34, 0.10 * side, 0.30), Vector3.ZERO, Vector3.ONE, Vector3.ONE * 0.25, Vector3(side * 0.7, 0.85, 1.9), Vector3.ZERO, 2.6)
	for side: float in [-1.0, 1.0]:
		var size := Vector3(0.075, 1.65, 0.075)
		var shift := Vector3(side * 0.62, 0, 0.48)
		_add_piece(facet_mesh(), Color("9defffbc"), shift, Vector3(PI * 0.5, -side * 0.11, 0), size, size * 0.18, Vector3(-side * 1.3, 0, 1.8))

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
	_add_ground_ring(Color(1.0, 0.46, 0.10), 2.5)
	_add_halo(Vector3.ZERO, Color(1.0, 0.32, 0.04, 0.95), 3.6)
	_add_flash(Vector3.ZERO, Color(1, 0.96, 0.65), 2.4)
	_add_piece(_burst_mesh(), gold, Vector3.ZERO, Vector3.ZERO, Vector3.ONE * 0.62, Vector3.ONE * 2.7)
	# A rising spray with an incandescent center, distinct from the moon ripple.
	_add_piece(facet_mesh(), gold, Vector3.ZERO, Vector3.ZERO, Vector3.ONE * 0.74, Vector3(0.05, 1.15, 0.05), Vector3.UP * 1.7)
	var ember := Vector3(0.38, 1.22, 0.38)
	for i in range(7):
		var a: float = float(i) * (TAU / 7.0) + randf_range(-0.22, 0.22)
		var radial := Vector3(cos(a), 0.0, sin(a))
		var vel := radial * randf_range(2.4, 4.8) + Vector3.UP * randf_range(1.8, 4.4)
		var tilt := Vector3(vel.angle_to(Vector3.UP), PI * 0.5 - a, 0)
		_add_piece(facet_mesh(), gold if i % 2 == 0 else red_orange, radial * 0.16, tilt, ember, ember * 0.22, vel, Vector3.ZERO, 3.0, 0.09 * (i % 3))
	_add_light(gold, 3.2, 5.5, Vector3(0.0, 0.25, 0.0))

func _build_fire_trail() -> void:
	for i in range(2):
		var side := float(i * 2 - 1)
		var tint := Color("ff5016af") if i == 0 else Color("ffbf35dc")
		var size := Vector3(0.26, 1.54, 0.26) if i == 0 else Vector3(0.13, 1.14, 0.13)
		var velocity := Vector3(side * randf_range(0.2, 0.8), randf_range(0.65, 1.8), 0.75)
		_add_piece(facet_mesh(), tint, Vector3(side * 0.065, 0, 0), Vector3(1.48, 0, 0), size, size * 0.16, velocity)

func _build_blood_bloom() -> void:
	# Inward motion distinguishes the siphon from an outgoing damage pulse.
	var red := Color("ff214ecf")
	var rose := Color("ff99a7ed")
	_add_torus(0.68, 0.72, red, Vector3.DOWN * 0.69, Vector3.ZERO, Vector3.ONE * 2.5, Vector3.ONE * 0.3)
	for i in 8:
		var angle := TAU * i / 8.0
		var from := Vector3(cos(angle) * 1.55, -0.62, sin(angle) * 1.55)
		var rotation := Vector3(0.0, -angle, -1.1)
		_add_piece(facet_mesh(), rose if i % 2 else red, from, rotation, Vector3(0.12, 0.54, 0.12), Vector3.ONE * 0.04, -from / duration, Vector3.ZERO, 1.65)

func _build_strength_burst() -> void:
	var bronze := Color(0.88, 0.46, 0.12, 0.88)
	var gold := Color(1.0, 0.82, 0.28, 0.94)
	_add_torus(0.62, 0.72, bronze, Vector3(0.0, 0.12, 0.0), Vector3.ZERO, Vector3.ONE * 0.45, Vector3.ONE * 2.6, 2.5)
	_add_torus(0.38, 0.50, gold, Vector3(0.0, 0.30, 0.0), Vector3.ZERO, Vector3.ONE * 0.45, Vector3.ONE * 2.1, 2.9)
	for i in range(8):
		var a: float = float(i) * (TAU / 8.0)
		var size := Vector3(0.2, 0.85, 0.2)
		var orig := Vector3(cos(a) * 0.65, 0.35, sin(a) * 0.65)
		var vel := Vector3(cos(a) * 0.6, randf_range(2.6, 4.2), sin(a) * 0.6)
		_add_piece(facet_mesh(), gold if i % 2 == 0 else bronze, orig, Vector3(0, -a, -0.23), size, size * Vector3(0.4, 1.5, 0.4), vel, Vector3.ZERO, 2.8, (i % 2) * 0.14)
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
		var size := Vector3(0.12, 1.12, 0.68)
		_add_piece(facet_mesh(), Color(jade, 0.64), Vector3(cos(a), 0.85, sin(a)) * 0.9, Vector3(0, -a, 0), size * 0.2, size, Vector3.UP * 0.6)
	_add_light(jade, 2.2, 4.5, Vector3(0.0, 1.0, 0.0))

func _build_jade_shatter() -> void:
	var jade := Color(0.46, 0.98, 0.76, 0.92)
	var deep_jade := Color(0.24, 0.84, 0.58, 0.86)
	_add_torus(0.72, 0.80, jade, Vector3(0.0, 0.95, 0.0), Vector3.ZERO, Vector3.ONE * 0.7, Vector3.ONE * 2.1, 2.5)
	for i in range(8):
		var a: float = float(i) * (TAU / 8.0) + randf_range(-0.15, 0.15)
		var size := Vector3(0.28, 0.62, 0.13)
		var vel := Vector3(cos(a) * randf_range(2.4, 4.2), randf_range(0.5, 2.2), sin(a) * randf_range(2.4, 4.2))
		_add_piece(facet_mesh(), jade if i % 2 == 0 else deep_jade, Vector3(cos(a) * 0.5, 0.95, sin(a) * 0.5), Vector3(randf(), a, randf()), size, size * 0.35, vel, Vector3(5.0, -4.0, 6.0), 2.8)
	_add_light(jade, 2.4, 4.5, Vector3(0.0, 1.0, 0.0))

func _build_heal_bloom() -> void:
	var leaf := Color("75ee59dd")
	var light := Color("ecff98ec")
	_add_torus(0.55, 0.60, leaf, Vector3.DOWN * 0.34, Vector3.ZERO, Vector3.ONE * 0.45, Vector3.ONE * 2.0)
	_add_halo(Vector3.UP * 0.28, Color(leaf, 0.44), 2.1)
	for i in range(8):
		var a := TAU * i / 8.0
		var radial := Vector3(cos(a), 0, sin(a))
		var petal := Vector3(0.07, 0.55, 0.3)
		var vel := radial * 0.7 + Vector3.UP * (2.1 if i % 2 == 1 else 3.2)
		_add_piece(facet_mesh(), leaf if i % 2 == 1 else light, radial * 0.46, Vector3(0, -a, -1.12), petal, petal * 0.54, vel, Vector3(0, 2.8, 1.9), 2.5, (i % 2) * 0.16)
	_add_light(leaf, 2.0, 4.5, Vector3.UP * 0.45)

func _build_essence_bloom() -> void:
	var blue := Color("52beffdb")
	var violet := Color("b5a0ffdd")
	for i in range(3):
		var tilt := Vector3(0.22, TAU * i / 3.0, 0)
		_add_crescent_arc(1.1, 1.9, 7, 0.12, blue if i == 0 else violet, Vector3.ZERO, tilt, Vector3.ONE, Vector3.ONE * 0.28, Vector3.UP * 1.1, 5.5)
	_add_halo(Vector3.UP * 0.5, Color(blue, 0.5), 1.9)
	_add_light(blue, 1.8, 4.0, Vector3.UP * 0.45)

func _build_speed_burst() -> void:
	var sky := Color(0.48, 0.84, 1.0, 0.90)
	var violet := Color(0.68, 0.54, 0.98, 0.84)
	for side in [-1.0, 1.0]:
		var tilt := Vector3(0.12, side * PI * 0.5, side * 0.48)
		var origin := Vector3(side * 0.22, 0.7, 0)
		_add_crescent_arc(0.7, 2.9, 7, 0.14, violet, origin, tilt, Vector3.ONE * 0.55, Vector3(2, 1, 1), Vector3.BACK * 2.2)
	for i in range(7):
		var lateral := lerpf(-0.7, 0.7, float(i) / 6.0)
		var size := Vector3(0.095, randf_range(0.9, 1.65), 0.095)
		var at := Vector3(lateral, randf_range(0.4, 1.4), 0)
		var vel := Vector3.BACK * randf_range(3.5, 5.5)
		_add_piece(facet_mesh(), sky if i % 2 == 0 else violet, at, Vector3(PI * 0.5, 0, 0), size, size * Vector3(0.4, 1.4, 0.4), vel)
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
	var cyan := Color("59f6e8e6")
	var core := Color("ebfffbf6")
	_add_wind_ring(cyan, 0.15)
	_add_torus(0.55, 0.62, Color(cyan, 0.75), Vector3.UP * 0.07, Vector3.ZERO, Vector3.ONE * 0.5, Vector3.ONE * 2.7, 2.4)
	_add_torus(0.514, 0.56, cyan, Vector3.UP * 0.25, Vector3.ZERO, Vector3.ONE * 1.8, Vector3.ONE * 0.24, 2.0, 0.18)
	# A pair of outward-canted spirit blades frames the rider, clear of the head.
	for side: float in [-1.0, 1.0]:
		var axis := Vector3(0.24 * side, 0.97, 0)
		var hilt := Vector3(0.60 * side, 0.16, 0.05)
		var blade := Vector3(0.23, 1.45, 0.16)
		var guard := Vector3(0.098, 0.57, 0.09)
		var tilt := Vector3(0, 0, -side * 0.24)
		_add_piece(facet_mesh(), core, hilt + axis * 0.38, tilt, blade * 0.65, blade, axis * 2.9)
		_add_piece(facet_mesh(), Color("ffdb85"), hilt, tilt + Vector3.BACK * PI * 0.5, guard, guard * 0.75, axis * 2.9)

func _build_wing_launch() -> void:
	var white := Color(0.94, 0.96, 0.90, 0.88)
	var sky := Color(0.76, 0.92, 0.96, 0.80)
	_add_torus(0.55, 0.62, Color(0.72, 0.96, 0.88, 0.70), Vector3.UP * 0.07, Vector3.ZERO, Vector3.ONE * 0.5, Vector3.ONE * 2.7, 2.3)
	for side in [-1.0, 1.0]:
		for i in range(3):
			var size := Vector3(0.26, 1.65 - i * 0.21, 0.14)
			var base := Vector3(0.42 * side, 0.95 - i * 0.11, 0)
			var tilt := Vector3(0, 0, -side * (0.78 + i * 0.27))
			var vel := Vector3(2.5 * side, 1.7 - i * 0.32, 0)
			_add_piece(facet_mesh(), white if i % 2 == 0 else sky, base, tilt, size * 0.44, size, vel, Vector3(0, 0, side * 0.68))
		_add_twinkle(Vector3(1.05 * side, 1.55, 0.0), Color(0.92, 1.0, 0.95, 0.92), 0.72, 0.38, Vector3(1.4 * side, 0.9, 0.0))
		_add_twinkle(Vector3(0.62 * side, 0.55, 0.15), Color(1.0, 0.90, 0.62, 0.90), 0.56, 0.60, Vector3(1.0 * side, 0.5, 0.3))

func _build_flight_trail() -> void:
	# Local +Z follows the wake, including when flying backwards or vertically.
	var wings := kind == "wing_trail"
	var color := Color("7df5d8d9") if wings else Color("6fc4ffd9")
	var length := 2.0 if empowered else 1.25
	var width := 0.88 if wings else 0.21
	for side: float in [-1.0, 1.0]:
		var origin := Vector3(side * width, 0.0, length * 0.48)
		var size := Vector3(0.155, length, 0.075)
		var velocity := Vector3(side * (0.65 if wings else 0.18), 0, 2.2)
		var roll := side * (0.24 if wings else 0.05)
		_add_piece(facet_mesh(), color, origin, Vector3(PI * 0.5, roll, 0), size, size * Vector3(0.12, 1.5, 0.12), velocity)
	_add_halo(Vector3(0.0, 0.0, length * 0.45), Color(color, 0.20), 1.55 if wings else 1.25)
	for side: float in [-1.0, 1.0]:
		var tip := Vector3(side * width, -0.06, length * 0.85)
		_add_twinkle(tip, Color(1.0, 0.92, 0.66, 0.92) if empowered else Color(0.90, 1.0, 0.97, 0.90), 0.60, 0.30 + (0.28 if side > 0.0 else 0.0), Vector3(side * 0.8, -0.55, 1.6))
	var ribbon := Vector3(0.09, length * 1.15, 0.055)
	var ribbon_col := Color(1.0, 0.90, 0.62, 0.85) if empowered else (Color(0.92, 1.0, 0.97, 0.72) if wings else Color(0.82, 0.96, 1.0, 0.78))
	_add_piece(facet_mesh(), ribbon_col, Vector3(0.0, -0.04, length * 0.52), Vector3(PI * 0.5, 0.0, 0.0), ribbon, ribbon * Vector3(0.10, 1.45, 0.10), Vector3(0.0, 0.22, 2.0), Vector3.ZERO, 2.6)

func _add_wind_ring(color: Color, height: float) -> void:
	for side: float in [-1.0, 1.0]:
		var angle := Vector3(0, side * PI * 0.5, 0)
		_add_crescent_arc(0.75, 2.7, 6, 0.067, color, Vector3.UP * height, angle, Vector3.ONE * 0.35, Vector3.ONE * 1.85, Vector3.UP * 0.24, 3.0)

func _build_landing() -> void:
	_add_wind_ring(Color("bbf4e7cd"), 0.025)
	_add_piece(_burst_mesh(), Color("72f5d8cd"), Vector3.UP * 0.06, Vector3.ZERO, Vector3.ONE * 0.28, Vector3.ONE * 2.1)
	for i in 5:
		var angle := TAU * i / 5.0
		var outward := Vector3(sin(angle), 0, cos(angle))
		var size := Vector3(0.085, 0.42, 0.055)
		var tilt := Vector3(1.16, angle, 0)
		_add_piece(facet_mesh(), Color("ddfff6c2"), outward * 0.26 + Vector3.UP * 0.06, tilt, size, size * 0.16, outward * 3.3 + Vector3.UP * 0.8)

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

# Khai Khieu: the aperture opens. A gold ground seal, a soft pillar of
# moonlight, a crescent turning above the head and motes spiralling up.
# Sixteen pieces and one budgeted light, once per character.
func _build_khai_khieu() -> void:
	var gold := Color(1.0, 0.84, 0.42, 0.92)
	var moon := Color(0.62, 0.93, 1.0, 0.90)
	var silver := Color(0.94, 1.0, 1.0, 0.96)
	_add_torus(0.86, 0.92, gold, Vector3.UP * 0.07, Vector3.ZERO, Vector3.ONE * 0.45, Vector3(2.55, 1.0, 2.55), 2.7)
	_add_torus(0.65, 0.70, moon, Vector3.UP * 0.10, Vector3.ZERO, Vector3.ONE * 0.45, Vector3(2.2, 1.0, 2.2), 2.5, 0.14)
	_add_torus(0.44, 0.50, silver, Vector3.UP * 0.13, Vector3.ZERO, Vector3.ONE * 0.4, Vector3(1.55, 1.0, 1.55), 2.6, 0.28)
	var pillar := CylinderMesh.new()
	pillar.top_radius = 0.42
	pillar.bottom_radius = 0.66
	pillar.height = 3.3
	pillar.radial_segments = 14
	var pillar_mat := _add_piece(pillar, Color(0.78, 0.94, 1.0, 0.10), Vector3.UP * 1.65, Vector3.ZERO, Vector3(0.55, 0.25, 0.55), Vector3(1.05, 1.0, 1.05), Vector3.ZERO, Vector3(0.0, 1.6, 0.0), 1.7, 0.08)
	pillar_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_add_halo(Vector3.UP * 1.25, Color(moon, 0.27), 3.1)
	_add_crescent_arc(0.66, 2.55, 8, 0.13, silver, Vector3.UP * 2.42, Vector3(0.30, 0.0, 0.0), Vector3.ONE * 0.5, Vector3.ONE * 1.12, Vector3.UP * 0.35, 2.6, 3.0)
	_add_crescent_arc(0.50, 2.3, 7, 0.07, gold, Vector3.UP * 2.42, Vector3(0.30, PI, 0.0), Vector3.ONE * 0.5, Vector3.ONE * 1.12, Vector3.UP * 0.35, -2.6, 2.8)
	for i in range(10):
		var a: float = TAU * float(i) / 10.0
		var mote := _small_sphere()
		mote.radius = 0.05
		mote.height = 0.10
		var origin := Vector3(cos(a) * 0.85, 0.18, sin(a) * 0.85)
		var vel := Vector3(-sin(a) * 1.5, 2.35, cos(a) * 1.5)
		_add_piece(mote, gold if i % 2 == 0 else moon, origin, Vector3.ZERO, Vector3.ONE, Vector3.ONE * 0.3, vel, Vector3.ZERO, 2.8, float(i % 5) * 0.07)
	_add_light(Color(1.0, 0.88, 0.55), 2.6, 6.2, Vector3.UP * 1.3)

# Cultivation aura while absorbing a primeval stone: essence spirals inward
# and up into the aperture. No light of its own; the caller re-spawns it on
# a slow timer, so at most two overlap.
func _build_cultivation_aura() -> void:
	var teal := Color(0.45, 0.98, 0.78, 0.85)
	var pale := Color(0.82, 1.0, 0.92, 0.80)
	var gold := Color(1.0, 0.88, 0.55, 0.85)
	_add_torus(0.80, 0.90, Color(teal, 0.72), Vector3.UP * 0.07, Vector3.ZERO, Vector3(1.9, 1.0, 1.9), Vector3(0.85, 1.0, 0.85), 2.3)
	_add_torus(0.52, 0.58, Color(pale, 0.60), Vector3.UP * 0.34, Vector3(0.16, 0.0, 0.10), Vector3.ONE * 1.25, Vector3.ONE * 0.62, 2.2, 0.16)
	_add_halo(Vector3.UP * 0.95, Color(teal, 0.34), 2.55)
	_add_crescent_arc(0.52, 2.4, 7, 0.09, Color(gold, 0.88), Vector3.UP * 1.05, Vector3(0.35, 0.0, 0.0), Vector3.ONE * 0.7, Vector3.ONE * 1.05, Vector3.UP * 0.85, 3.4, 2.8)
	for i in range(6):
		var ga: float = TAU * float(i) / 6.0 + 0.2
		_add_twinkle(Vector3(cos(ga) * 1.08, 0.16, sin(ga) * 1.08), gold if i % 2 == 0 else pale, 0.62, float(i % 3) * 0.20, Vector3(0.0, 0.55, 0.0))
	for i in range(10):
		var a: float = TAU * float(i) / 10.0 + 0.4
		var mote := _small_sphere()
		mote.radius = 0.075
		mote.height = 0.15
		var origin := Vector3(cos(a) * 1.12, 0.22 + float(i % 3) * 0.22, sin(a) * 1.12)
		var vel := Vector3(-cos(a) * 1.05 - sin(a) * 0.85, 1.55, -sin(a) * 1.05 + cos(a) * 0.85)
		_add_piece(mote, gold if i % 3 == 0 else teal, origin, Vector3.ZERO, Vector3.ONE, Vector3.ONE * 0.35, vel, Vector3.ZERO, 2.6, float(i % 4) * 0.09)

# Song Nguyet cast flare: twin mirrored crescents announce the pair before
# the blades separate. The projectiles carry the gold accent from here.
func _build_song_nguyet_cast() -> void:
	var moon := Color(0.45, 0.92, 0.99, 0.90)
	var gold := Color(1.0, 0.86, 0.46, 0.92)
	for side: float in [-1.0, 1.0]:
		var tilt := Vector3(0.0, side * 0.42, side * 0.55)
		_add_crescent_arc(0.58, 2.45, 7, 0.12, moon, Vector3(side * 0.34, 0.05, -0.22), tilt, Vector3.ONE * 0.6, Vector3.ONE * 1.72, Vector3(side * 0.9, 0.25, -1.6), side * 2.2, 2.9)
		_add_crescent_arc(0.44, 2.2, 6, 0.05, gold, Vector3(side * 0.34, 0.05, -0.26), tilt, Vector3.ONE * 0.6, Vector3.ONE * 1.72, Vector3(side * 0.9, 0.25, -1.6), side * 2.2, 3.0)
	_add_halo(Vector3(0.0, 0.05, -0.25), Color(moon, 0.48), 2.45)
	_add_flash(Vector3(0.0, 0.05, -0.30), Color(1.0, 0.94, 0.72, 0.96), 1.7)
	for side: float in [-1.0, 1.0]:
		_add_twinkle(Vector3(side * 0.85, 0.48, -0.35), gold, 0.74, 0.34, Vector3(side * 1.1, 0.8, -1.3))
		_add_twinkle(Vector3(side * 0.55, -0.38, -0.25), Color(0.92, 1.0, 1.0, 0.94), 0.60, 0.58, Vector3(side * 0.8, 0.3, -1.1))
