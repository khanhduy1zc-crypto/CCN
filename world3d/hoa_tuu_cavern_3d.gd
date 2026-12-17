extends Node3D
class_name HoaTuuCavern3D

const WuxiaStyleScript: GDScript = preload("res://world3d/wuxia_style_3d.gd")

const WORLD_HALF: float = 45.0
const BOUNDARY_WALL_POS: float = 44.0
const MESH_HALF: float = 72.0
const GRID_STEP: float = 1.5
const WINE_LEVEL: float = 0.05
const CHANNEL_WEST_X: float = -15.0
const CHANNEL_EAST_X: float = 15.0
const CHANNEL_HALF_WIDTH: float = 3.0
const CHANNEL_Z_MIN: float = -13.0
const CHANNEL_Z_MAX: float = 29.5
const BRIDGE_Z_SOUTH: float = 12.0
const BRIDGE_Z_NORTH: float = -4.0
const BRIDGE_HALF_LEN_X: float = 5.5
const BRIDGE_HALF_WIDTH_Z: float = 2.6

var map_id: String = "bi_dong_hoa_tuu"
var map_data: Dictionary = {"name": "Bí Động Hoa Tửu"}
var buildings_meta: Array[Dictionary] = []
var npcs_meta: Array[Dictionary] = []
var enemy_spawns_meta: Array[Dictionary] = []
var resources_meta: Array[Dictionary] = []

var _wine_material: Material = null
var _wine_time: float = 0.0
var _relic_orb: MeshInstance3D = null
var _relic_base_y: float = 0.0
var _altar_motes: Array[Dictionary] = []
var _mats: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 20260606
	_init_materials()
	_build_environment_and_lighting()
	_build_terrain_mesh()
	_build_wine_spirit_channels()
	_build_boundary_walls()
	_build_bridges()
	_build_south_exit_portal()
	_build_north_inheritance_altar()
	_build_sanctum_architecture()
	_build_cavern_crystals_and_monoliths()
	_build_perimeter_cavern_cliffs()
	_populate_npcs_metadata()
	_populate_enemies_metadata()
	_populate_resources_metadata()

func _process(delta: float) -> void:
	_wine_time += delta
	if _relic_orb != null:
		_relic_orb.position.y = _relic_base_y + sin(_wine_time * 2.2) * 0.16
		_relic_orb.rotation.y += delta * 0.9
	for mote in _altar_motes:
		var node: MeshInstance3D = mote["node"] as MeshInstance3D
		if node == null:
			continue
		var angle: float = _wine_time * float(mote["speed"]) + float(mote["phase"])
		var center: Vector3 = mote["center"]
		var rad: float = float(mote["radius"])
		node.position = Vector3(
			center.x + cos(angle) * rad,
			center.y + sin(_wine_time * 1.8 + float(mote["phase"])) * float(mote["bob_amp"]),
			center.z + sin(angle) * rad
		)

# ---------------------------------------------------------------------------
# Pure Analytical Cavern Terrain, Wine Moat, Bridge & Biome Queries
# ---------------------------------------------------------------------------

static func _smooth_step(edge0: float, edge1: float, x: float) -> float:
	if is_equal_approx(edge0, edge1):
		return 0.0 if x < edge0 else 1.0
	var t: float = clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func get_map_half_extent() -> float:
	return WORLD_HALF

func is_on_bridge(x: float, z: float) -> bool:
	var on_bridge_z: bool = absf(z - BRIDGE_Z_SOUTH) <= BRIDGE_HALF_WIDTH_Z or absf(z - BRIDGE_Z_NORTH) <= BRIDGE_HALF_WIDTH_Z
	if not on_bridge_z:
		return false
	return absf(x - CHANNEL_WEST_X) <= BRIDGE_HALF_LEN_X or absf(x - CHANNEL_EAST_X) <= BRIDGE_HALF_LEN_X

func is_water_at(x: float, z: float) -> bool:
	return is_water_blocked(x, z, false)

func is_water_blocked(x: float, z: float, airborne: bool) -> bool:
	if airborne:
		return false
	if is_on_bridge(x, z):
		return false
	if z < CHANNEL_Z_MIN or z > CHANNEL_Z_MAX:
		return false
	var in_west: bool = absf(x - CHANNEL_WEST_X) <= CHANNEL_HALF_WIDTH
	var in_east: bool = absf(x - CHANNEL_EAST_X) <= CHANNEL_HALF_WIDTH
	if (in_west or in_east) and get_terrain_height(x, z) < WINE_LEVEL - 0.03:
		return true
	return false

func is_walkable_world(where: Variant, traversal_mode: String = "ground") -> bool:
	var wx: float = where.x if where is Vector3 else float(where.x)
	var wz: float = where.z if where is Vector3 else float(where.y)
	if absf(wx) > 42.5 or absf(wz) > 42.5:
		return false
	return not is_water_blocked(wx, wz, traversal_mode != "ground")

func allows_aerial() -> bool:
	return true

func spawn_point(_entry: String = "start") -> Vector3:
	return Vector3(0.0, get_walkable_height(0.0, 30.0), 30.0)

func get_zone_at(_pos: Vector3) -> Dictionary:
	return {"id": "bi_dong_hoa_tuu", "name": "Bí Động Hoa Tửu Hành Giả"}

func get_bridge_deck_height(x: float, z: float) -> float:
	var bz: float = BRIDGE_Z_SOUTH if absf(z - BRIDGE_Z_SOUTH) <= BRIDGE_HALF_WIDTH_Z else BRIDGE_Z_NORTH
	var cx: float = CHANNEL_WEST_X if x < 0.0 else CHANNEL_EAST_X
	var y_left: float = get_terrain_height(cx - BRIDGE_HALF_LEN_X, bz)
	var y_right: float = get_terrain_height(cx + BRIDGE_HALF_LEN_X, bz)
	var base_y: float = maxf(y_left, y_right) + 0.06
	var t: float = clampf((x - (cx - BRIDGE_HALF_LEN_X)) / (BRIDGE_HALF_LEN_X * 2.0), 0.0, 1.0)
	return base_y + sin(t * PI) * 0.56

func get_walkable_height(x: float, z: float) -> float:
	if is_on_bridge(x, z):
		return get_bridge_deck_height(x, z)
	return get_terrain_height(x, z)

func get_terrain_height(x: float, z: float) -> float:
	var ripple: float = 0.08 * sin(x * 0.14) * cos(z * 0.13) + 0.05 * cos((x - z) * 0.19)
	var h: float = 0.50 + ripple

	# Flatten central causeway, entrance apron, and side combat clearings
	var w_causeway: float = (1.0 - _smooth_step(3.5, 7.5, absf(x))) * _smooth_step(-14.0, -8.0, z) * (1.0 - _smooth_step(33.0, 39.0, z))
	h = lerpf(h, 0.50, w_causeway * 0.85)

	# Terraced Northern Sanctum rising smoothly to y = 2.40m for z < -18
	var w_sanctum: float = _smooth_step(-12.0, -18.0, z)
	var sanctum_h: float = 2.40
	var d_altar: float = Vector2(x, z + 32.0).length()
	var w_altar_dais: float = 1.0 - _smooth_step(3.6, 5.4, d_altar)
	sanctum_h = lerpf(sanctum_h, 2.75, w_altar_dais)
	h = lerpf(h, sanctum_h, w_sanctum)

	# Carve glowing wine-spirit moat channels at x in [-18, -12] and [12, 18]
	if z >= CHANNEL_Z_MIN - 2.0 and z <= CHANNEL_Z_MAX + 2.0:
		var dist_west: float = absf(x - CHANNEL_WEST_X)
		var dist_east: float = absf(x - CHANNEL_EAST_X)
		var dist_ch: float = minf(dist_west, dist_east)
		var z_mask: float = _smooth_step(CHANNEL_Z_MIN - 1.5, CHANNEL_Z_MIN + 1.0, z) * (1.0 - _smooth_step(CHANNEL_Z_MAX - 1.0, CHANNEL_Z_MAX + 1.5, z))
		var bank_w: float = (1.0 - _smooth_step(3.0, 5.4, dist_ch)) * z_mask
		h = lerpf(h, 0.44, bank_w * 0.72)
		var carve_w: float = (1.0 - _smooth_step(1.8, 3.8, dist_ch)) * z_mask
		h = lerpf(h, -0.88, carve_w)

	# Outer subterranean cavern cliff walls beyond +/- 44.0
	var edge_x: float = maxf(0.0, absf(x) - BOUNDARY_WALL_POS)
	var edge_z: float = maxf(0.0, absf(z) - BOUNDARY_WALL_POS)
	var edge_dist: float = maxf(edge_x, edge_z)
	if edge_dist > 0.0:
		var wall_rise: float = edge_dist * 0.78 + pow(edge_dist / 10.0, 1.35) * 3.8
		var crag_noise: float = (1.25 * absf(sin(x * 0.17 + z * 0.11)) + 0.85 * cos(x * 0.23 - z * 0.19)) * _smooth_step(1.0, 9.0, edge_dist)
		h += wall_rise + crag_noise

	return h

func _get_walkway_weight(x: float, z: float) -> float:
	var w_main: float = (1.0 - _smooth_step(2.8, 5.0, absf(x))) * _smooth_step(-34.0, -30.0, z) * (1.0 - _smooth_step(34.0, 38.0, z))
	var w_br_south: float = (1.0 - _smooth_step(2.0, 3.6, absf(z - BRIDGE_Z_SOUTH))) * (1.0 - _smooth_step(26.0, 31.0, absf(x)))
	var w_br_north: float = (1.0 - _smooth_step(2.0, 3.6, absf(z - BRIDGE_Z_NORTH))) * (1.0 - _smooth_step(26.0, 31.0, absf(x)))
	var w_exit_pad: float = 1.0 - _smooth_step(4.5, 7.5, Vector2(x, z - 31.5).length())
	return clampf(maxf(maxf(w_main, w_exit_pad), maxf(w_br_south, w_br_north)), 0.0, 1.0)

func get_biome_color_at(x: float, z: float) -> Color:
	var h: float = get_terrain_height(x, z)
	var eps: float = 0.9
	var hx: float = get_terrain_height(x + eps, z) - get_terrain_height(x - eps, z)
	var hz: float = get_terrain_height(x, z + eps) - get_terrain_height(x, z - eps)
	var normal: Vector3 = Vector3(-hx, 2.0 * eps, -hz).normalized()

	# Obsidian cavern floor base (lifted albedo for clear stone texture detail)
	var obsidian: Color = Color(0.16, 0.17, 0.20)
	var mottle: float = 0.5 + 0.5 * sin(x * 0.22) * cos(z * 0.24)
	var col: Color = obsidian.lerp(Color(0.21, 0.23, 0.27), mottle * 0.65)

	# Flagstone causeway & bridge paths
	var walk_w: float = _get_walkway_weight(x, z)
	col = col.lerp(Color(0.28, 0.31, 0.33), walk_w * 0.85)

	# Jade-crystal sanctum floor (z < -16)
	var w_sanctum: float = _smooth_step(-13.5, -18.5, z)
	if w_sanctum > 0.01:
		var d_arena: float = Vector2(x, z + 20.0).length()
		var arena_ring: float = 1.0 - _smooth_step(0.9, 2.2, absf(d_arena - 14.0))
		var inner_ring: float = 1.0 - _smooth_step(0.7, 1.8, absf(d_arena - 6.5))
		var jade_floor: Color = Color(0.13, 0.31, 0.28).lerp(Color(0.20, 0.48, 0.41), clampf(arena_ring + inner_ring * 0.8, 0.0, 1.0))
		var d_altar: float = Vector2(x, z + 32.0).length()
		var w_altar: float = 1.0 - _smooth_step(3.4, 5.2, d_altar)
		jade_floor = jade_floor.lerp(Color(0.28, 0.58, 0.46), w_altar * 0.85)
		col = col.lerp(jade_floor, w_sanctum)

	# Wine-amber channel banks and glowing submerged channel bed
	if z >= CHANNEL_Z_MIN - 1.5 and z <= CHANNEL_Z_MAX + 1.5:
		var dist_ch: float = minf(absf(x - CHANNEL_WEST_X), absf(x - CHANNEL_EAST_X))
		var z_mask: float = _smooth_step(CHANNEL_Z_MIN - 1.2, CHANNEL_Z_MIN + 0.8, z) * (1.0 - _smooth_step(CHANNEL_Z_MAX - 0.8, CHANNEL_Z_MAX + 1.2, z))
		var w_bank: float = (1.0 - _smooth_step(2.8, 5.2, dist_ch)) * z_mask
		col = col.lerp(Color(0.42, 0.30, 0.16), w_bank * 0.82)
		if h < WINE_LEVEL:
			var w_bed: float = _smooth_step(WINE_LEVEL, -0.55, h)
			col = col.lerp(Color(0.58, 0.36, 0.11), w_bed * 0.90)

	# Steep cliff basalt blending
	var slope_rock: float = _smooth_step(0.84, 0.56, normal.y)
	col = col.lerp(Color(0.18, 0.19, 0.23), slope_rock)
	if h > 5.0:
		col = col.lerp(Color(0.14, 0.17, 0.21), _smooth_step(5.0, 14.0, h) * 0.65)

	return col

# ---------------------------------------------------------------------------
# Materials, Subterranean Environment & Lighting
# ---------------------------------------------------------------------------

func _make_mat(albedo: Color, rough: float = 0.85, _metal: float = 0.0, emit: Color = Color.BLACK, emit_energy: float = 0.0, style_kind: String = "stone") -> Material:
	return WuxiaStyleScript.make_wuxia_prop_material(albedo, style_kind, rough, emit, emit_energy)

func _init_materials() -> void:
	_mats["obsidian"] = _make_mat(Color(0.12, 0.15, 0.20), 0.90, 0.0, Color.BLACK, 0.0, "stone")
	_mats["basalt"] = _make_mat(Color(0.20, 0.24, 0.28), 0.86, 0.0, Color.BLACK, 0.0, "stone")
	_mats["stone_carved"] = _make_mat(Color(0.32, 0.36, 0.38), 0.80, 0.0, Color.BLACK, 0.0, "stone")
	_mats["stone_jade"] = _make_mat(Color(0.15, 0.40, 0.35), 0.64, 0.0, Color.BLACK, 0.0, "stone")
	_mats["crystal_jade"] = _make_mat(Color(0.22, 0.92, 0.72), 0.20, 0.10, Color(0.18, 0.84, 0.62), 1.85, "crystal")
	_mats["crystal_amber"] = _make_mat(Color(0.98, 0.70, 0.22), 0.22, 0.10, Color(0.95, 0.56, 0.14), 2.05, "crystal")
	_mats["brazier_glow"] = _make_mat(Color(1.0, 0.74, 0.28), 0.28, 0.0, Color(1.0, 0.60, 0.14), 2.35, "emissive")
	var portal_mat := StandardMaterial3D.new()
	portal_mat.albedo_color = Color(0.32, 0.94, 0.78, 0.62)
	portal_mat.roughness = 0.15
	portal_mat.emission_enabled = true
	portal_mat.emission = Color(0.24, 0.86, 0.68)
	portal_mat.emission_energy_multiplier = 1.65
	portal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats["portal_jade"] = portal_mat
	_mats["gold_relic"] = _make_mat(Color(0.94, 0.76, 0.26), 0.26, 0.65, Color(0.88, 0.60, 0.16), 1.05, "crystal")
	_mats["wine_jar"] = _make_mat(Color(0.58, 0.34, 0.14), 0.38, 0.08, Color(0.85, 0.48, 0.12), 0.42, "stone")
	_mats["void_arch"] = _make_mat(Color(0.03, 0.05, 0.06), 0.98, 0.0, Color.BLACK, 0.0, "stone")

func _build_environment_and_lighting() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.03, 0.06, 0.08)
	sky_mat.sky_horizon_color = Color(0.08, 0.16, 0.16)
	sky_mat.ground_bottom_color = Color(0.02, 0.04, 0.05)
	sky_mat.ground_horizon_color = Color(0.06, 0.12, 0.12)
	sky_mat.sun_angle_max = 12.0

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.38, 0.36)
	env.ambient_light_energy = 0.58
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.05, 0.11, 0.11)
	env.fog_light_energy = 0.65
	env.fog_density = 0.0055
	env.fog_sky_affect = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.34
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.10

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	# Subterranean jade-amber crystal fill light so actors and carvings remain crisp
	var cave_fill := DirectionalLight3D.new()
	cave_fill.name = "CavernFillLight"
	cave_fill.light_color = Color(0.78, 0.90, 0.82)
	cave_fill.light_energy = 0.88
	cave_fill.shadow_enabled = true
	cave_fill.directional_shadow_max_distance = 110.0
	cave_fill.shadow_bias = 0.03
	cave_fill.rotation = Vector3(-1.05, 0.42, 0.0)
	add_child(cave_fill)

# ---------------------------------------------------------------------------
# Terrain ArrayMesh, Wine-Spirit Channels & Boundary Walls
# ---------------------------------------------------------------------------

func _build_terrain_mesh() -> void:
	var n: int = int(round((MESH_HALF * 2.0) / GRID_STEP)) + 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	verts.resize(n * n)
	normals.resize(n * n)
	colors.resize(n * n)
	indices.resize((n - 1) * (n - 1) * 6)

	var eps: float = 0.8
	for iz in range(n):
		var z: float = -MESH_HALF + float(iz) * GRID_STEP
		for ix in range(n):
			var x: float = -MESH_HALF + float(ix) * GRID_STEP
			var y: float = get_terrain_height(x, z)
			var idx: int = iz * n + ix
			verts[idx] = Vector3(x, y, z)

			var hx: float = get_terrain_height(x + eps, z) - get_terrain_height(x - eps, z)
			var hz: float = get_terrain_height(x, z + eps) - get_terrain_height(x, z - eps)
			normals[idx] = Vector3(-hx, 2.0 * eps, -hz).normalized()
			colors[idx] = get_biome_color_at(x, z)

	var ptr: int = 0
	for iz in range(n - 1):
		for ix in range(n - 1):
			var a: int = iz * n + ix
			var b: int = a + 1
			var c: int = a + n
			var d: int = c + 1
			indices[ptr] = a
			indices[ptr + 1] = b
			indices[ptr + 2] = c
			indices[ptr + 3] = b
			indices[ptr + 4] = d
			indices[ptr + 5] = c
			ptr += 6

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var terrain_mat: Material = WuxiaStyleScript.make_cavern_terrain_material()

	var terrain_inst := MeshInstance3D.new()
	terrain_inst.name = "CavernTerrainMesh"
	terrain_inst.mesh = mesh
	terrain_inst.material_override = terrain_mat
	add_child(terrain_inst)
	terrain_inst.create_trimesh_collision()

func _build_wine_spirit_channels() -> void:
	_wine_material = WuxiaStyleScript.make_wine_spirit_material()

	var holder := Node3D.new()
	holder.name = "WineSpiritChannels"
	add_child(holder)

	var channel_len: float = (CHANNEL_Z_MAX - CHANNEL_Z_MIN) + 2.5
	var center_z: float = (CHANNEL_Z_MIN + CHANNEL_Z_MAX) * 0.5
	for pair in [["WestWineChannel", CHANNEL_WEST_X], ["EastWineChannel", CHANNEL_EAST_X]]:
		var plane := PlaneMesh.new()
		plane.size = Vector2(CHANNEL_HALF_WIDTH * 2.0 + 1.6, channel_len)
		plane.subdivide_width = 4
		plane.subdivide_depth = 16
		var inst := MeshInstance3D.new()
		inst.name = str(pair[0])
		inst.mesh = plane
		inst.material_override = _wine_material
		inst.position = Vector3(float(pair[1]), WINE_LEVEL, center_z)
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(inst)

		# Amber wine-spirit glow along the moat (balanced so channels retain amber swirl detail)
		_add_omni_light(holder, Vector3(float(pair[1]), 1.6, 20.0), Color(0.95, 0.56, 0.16), 10.5, 0.42)
		_add_omni_light(holder, Vector3(float(pair[1]), 1.6, 3.0), Color(0.95, 0.56, 0.16), 10.5, 0.42)

		# Carved jade-stone spout & tiered basin pouring wine-spirit at north channel head
		var cx: float = float(pair[1])
		_add_box_mesh(holder, Vector3(cx, 1.55, CHANNEL_Z_MIN - 0.8), Vector3(2.6, 2.2, 1.7), _mats["stone_carved"])
		_add_box_mesh(holder, Vector3(cx, 2.75, CHANNEL_Z_MIN - 0.8), Vector3(2.9, 0.34, 2.0), _mats["stone_jade"])
		_add_box_mesh(holder, Vector3(cx, 0.90, CHANNEL_Z_MIN + 0.1), Vector3(1.1, 1.5, 0.55), _mats["crystal_amber"])
		_add_box_mesh(holder, Vector3(cx, 0.35, CHANNEL_Z_MIN + 0.55), Vector3(2.2, 0.28, 1.1), _mats["stone_jade"])

func _build_boundary_walls() -> void:
	var holder := Node3D.new()
	holder.name = "BoundaryWalls"
	add_child(holder)

	var wall_len: float = BOUNDARY_WALL_POS * 2.0 + 8.0
	var walls: Array[Array] = [
		["WallNorth", Vector3(0.0, 8.0, -BOUNDARY_WALL_POS - 1.5), Vector3(wall_len, 20.0, 3.0)],
		["WallSouth", Vector3(0.0, 8.0, BOUNDARY_WALL_POS + 1.5), Vector3(wall_len, 20.0, 3.0)],
		["WallEast", Vector3(BOUNDARY_WALL_POS + 1.5, 8.0, 0.0), Vector3(3.0, 20.0, wall_len)],
		["WallWest", Vector3(-BOUNDARY_WALL_POS - 1.5, 8.0, 0.0), Vector3(3.0, 20.0, wall_len)]
	]
	for w in walls:
		var body := StaticBody3D.new()
		body.name = str(w[0])
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = w[1]
		var shape := BoxShape3D.new()
		shape.size = w[2]
		var col := CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
		holder.add_child(body)

# ---------------------------------------------------------------------------
# Stone Bridges Crossing Wine-Spirit Channels
# ---------------------------------------------------------------------------

func _build_bridges() -> void:
	var holder := Node3D.new()
	holder.name = "StoneBridges"
	add_child(holder)

	for pair in [["WestSouthBridge", CHANNEL_WEST_X, BRIDGE_Z_SOUTH], ["WestNorthBridge", CHANNEL_WEST_X, BRIDGE_Z_NORTH], ["EastSouthBridge", CHANNEL_EAST_X, BRIDGE_Z_SOUTH], ["EastNorthBridge", CHANNEL_EAST_X, BRIDGE_Z_NORTH]]:
		_create_stone_bridge(holder, str(pair[0]), float(pair[1]), float(pair[2]))

func _create_stone_bridge(parent: Node3D, bridge_name: String, cx: float, bz: float) -> void:
	var y_left: float = get_terrain_height(cx - BRIDGE_HALF_LEN_X, bz)
	var y_right: float = get_terrain_height(cx + BRIDGE_HALF_LEN_X, bz)
	var base_y: float = maxf(y_left, y_right) + 0.06

	var root := Node3D.new()
	root.name = bridge_name
	root.position = Vector3(cx, base_y, bz)
	parent.add_child(root)

	var segs: int = 9
	var total_len: float = BRIDGE_HALF_LEN_X * 2.0
	var seg_len: float = total_len / float(segs)
	for i in range(segs):
		var t: float = (float(i) + 0.5) / float(segs)
		var lx: float = -BRIDGE_HALF_LEN_X + t * total_len
		var ly: float = sin(t * PI) * 0.56
		var slope_angle: float = atan2(cos(t * PI) * PI * 0.56 / total_len, 1.0)
		var deck_mat: Material = _mats["stone_jade"] if (i == 0 or i == segs - 1) else _mats["stone_carved"]
		_add_box_mesh(root, Vector3(lx, ly - 0.14, 0.0), Vector3(seg_len + 0.14, 0.28, 4.6), deck_mat, Vector3(0.0, 0.0, slope_angle))

	for px in [-2.6, 2.6]:
		_add_box_mesh(root, Vector3(px, -0.95, 0.0), Vector3(0.95, 2.3, 4.7), _mats["basalt"])

	for side_z in [-2.28, 2.28]:
		for post_x in [-4.8, 0.0, 4.8]:
			var pt: float = (post_x + BRIDGE_HALF_LEN_X) / total_len
			var py: float = sin(pt * PI) * 0.56
			_add_box_mesh(root, Vector3(post_x, py + 0.48, side_z), Vector3(0.36, 0.96, 0.36), _mats["stone_carved"])
			_add_box_mesh(root, Vector3(post_x, py + 0.98, side_z), Vector3(0.44, 0.12, 0.44), _mats["stone_jade"])
		_add_box_mesh(root, Vector3(-2.4, 0.72, side_z), Vector3(4.6, 0.14, 0.18), _mats["stone_carved"], Vector3(0.0, 0.0, 0.09))
		_add_box_mesh(root, Vector3(2.4, 0.72, side_z), Vector3(4.6, 0.14, 0.18), _mats["stone_carved"], Vector3(0.0, 0.0, -0.09))
		_add_box_mesh(root, Vector3(-4.8, 1.12, side_z), Vector3(0.28, 0.32, 0.28), _mats["brazier_glow"])
		_add_box_mesh(root, Vector3(4.8, 1.12, side_z), Vector3(0.28, 0.32, 0.28), _mats["brazier_glow"])

	_add_omni_light(root, Vector3(0.0, 2.2, 0.0), Color(0.98, 0.72, 0.28), 11.0, 0.85)

# ---------------------------------------------------------------------------
# Key Story Landmarks: South Exit Portal & North Inheritance Altar
# ---------------------------------------------------------------------------

func _build_south_exit_portal() -> void:
	var pos := Vector3(0.0, get_terrain_height(0.0, 36.0), 36.0)
	var root := Node3D.new()
	root.name = "Building_exit_cavern"
	root.position = pos
	add_child(root)

	# Carved stone exit arch with Mossback Ruins gateway + translucent mist gateway
	_spawn_packed_model(root, "res://assets/models3d/ruins/MR_Gateway_Double.gltf", Vector3(0.0, 0.85, 0.0), 0.0, Vector3(0.54, 0.54, 0.48))
	_add_box_mesh(root, Vector3(0.0, 2.6, 0.4), Vector3(4.4, 4.8, 0.35), _mats["portal_jade"])
	_add_box_mesh(root, Vector3(0.0, 2.6, 1.1), Vector3(4.6, 4.9, 0.6), _mats["void_arch"])

	for sx in [-2.6, 2.6]:
		_add_cyl_mesh(root, Vector3(sx, 0.75, -1.8), 0.38, 0.48, 1.5, _mats["stone_carved"])
		_add_sphere_mesh(root, Vector3(sx, 1.65, -1.8), 0.30, _mats["crystal_jade"])
	_add_omni_light(root, Vector3(0.0, 2.8, -1.6), Color(0.36, 0.94, 0.76), 16.0, 1.4)

	var body := StaticBody3D.new()
	body.name = "BuildingCollider_exit_cavern"
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_add_box_collider(body, Vector3(-3.4, 2.8, 0.0), Vector3(2.4, 6.0, 2.8), Vector3.ZERO)
	_add_box_collider(body, Vector3(3.4, 2.8, 0.0), Vector3(2.4, 6.0, 2.8), Vector3.ZERO)
	_add_box_collider(body, Vector3(0.0, 2.8, 1.1), Vector3(4.8, 6.0, 0.9), Vector3.ZERO)

	buildings_meta.append({
		"id": "exit_cavern",
		"label": "Cửa Hang · Về Thanh Mao Sơn",
		"interact": "exit_cavern",
		"pos": pos,
		"radius": 4.5
	})

func _build_north_inheritance_altar() -> void:
	var pos := Vector3(0.0, get_terrain_height(0.0, -32.0), -32.0)
	var root := Node3D.new()
	root.name = "Building_inheritance_altar"
	root.position = pos
	add_child(root)

	# Stepped jade-obsidian inheritance dais with Mossback Ruins accents
	var dais_packed: PackedScene = load("res://assets/models3d/ruins/MR_Temple_Dais.gltf") as PackedScene
	if dais_packed != null:
		var dais_inst: Node3D = dais_packed.instantiate() as Node3D
		if dais_inst != null:
			dais_inst.position = Vector3(0.0, 0.72, 0.0)
			dais_inst.scale = Vector3(0.95, 0.42, 0.95)
			root.add_child(dais_inst)
	var col_packed: PackedScene = load("res://assets/models3d/ruins/MR_Column_Broken_Mid.gltf") as PackedScene
	if col_packed != null:
		for cx in [-4.8, 4.8]:
			var ci: Node3D = col_packed.instantiate() as Node3D
			if ci != null:
				ci.position = Vector3(cx, 0.68, -1.6)
				ci.rotation.y = 0.35 if cx < 0.0 else -0.35
				ci.scale = Vector3(0.55, 0.58, 0.55)
				root.add_child(ci)
	_add_cyl_mesh(root, Vector3(0.0, 0.22, 0.0), 4.6, 5.0, 0.44, _mats["basalt"])
	_add_cyl_mesh(root, Vector3(0.0, 0.56, 0.0), 3.0, 3.3, 0.28, _mats["stone_jade"])
	_add_box_mesh(root, Vector3(0.0, 1.35, -0.6), Vector3(1.5, 1.6, 1.2), _mats["stone_carved"])
	_add_box_mesh(root, Vector3(0.0, 2.95, -1.8), Vector3(2.5, 4.4, 0.65), _mats["stone_jade"])
	_add_box_mesh(root, Vector3(0.0, 5.25, -1.8), Vector3(3.1, 0.40, 1.05), _mats["stone_carved"])
	_add_box_mesh(root, Vector3(0.0, 3.20, -1.45), Vector3(0.95, 2.6, 0.14), _mats["crystal_amber"])

	# Hovering Wine-Spirit Gourd Relic (Tu Tuu Trung inheritance emblem)
	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.52
	orb_mesh.height = 1.04
	orb_mesh.radial_segments = 14
	orb_mesh.rings = 8
	_relic_orb = MeshInstance3D.new()
	_relic_orb.name = "HoaTuuRelicOrb"
	_relic_orb.mesh = orb_mesh
	_relic_orb.material_override = _mats["gold_relic"]
	_relic_base_y = 2.65
	_relic_orb.position = Vector3(0.0, _relic_base_y, -0.6)
	root.add_child(_relic_orb)
	_add_sphere_mesh(_relic_orb, Vector3(0.0, 0.58, 0.0), 0.30, _mats["crystal_amber"])
	_add_cyl_mesh(_relic_orb, Vector3(0.0, 0.88, 0.0), 0.08, 0.14, 0.22, _mats["gold_relic"])

	# Four corner jade-amber braziers around the dais
	for p in [Vector2(-3.2, -2.8), Vector2(3.2, -2.8), Vector2(-3.2, 2.4), Vector2(3.2, 2.4)]:
		_add_cyl_mesh(root, Vector3(p.x, 1.15, p.y), 0.34, 0.44, 1.8, _mats["stone_carved"])
		_add_sphere_mesh(root, Vector3(p.x, 2.20, p.y), 0.28, _mats["brazier_glow"])

	# Ambient spirit-mote clusters gently orbiting around Đài Truyền Thừa Hoa Tửu
	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.085
	mote_mesh.height = 0.17
	mote_mesh.radial_segments = 8
	mote_mesh.rings = 4
	var mote_specs: Array[Array] = [
		[Vector3(0.0, 2.55, -0.6), 1.35, 0.55, 0.0, 0.18, "crystal_amber"],
		[Vector3(0.0, 2.90, -0.6), 1.65, -0.45, 2.1, 0.22, "crystal_jade"],
		[Vector3(0.0, 2.35, -0.6), 1.95, 0.38, 4.2, 0.16, "brazier_glow"],
		[Vector3(-2.6, 2.05, 0.2), 0.75, 0.65, 0.8, 0.20, "crystal_jade"],
		[Vector3(-2.6, 2.45, 0.2), 0.55, -0.58, 3.6, 0.15, "crystal_amber"],
		[Vector3(2.6, 2.05, 0.2), 0.75, -0.62, 1.4, 0.20, "crystal_jade"],
		[Vector3(2.6, 2.45, 0.2), 0.55, 0.52, 4.7, 0.15, "brazier_glow"],
		[Vector3(0.0, 3.85, -1.2), 1.15, 0.48, 2.8, 0.18, "crystal_amber"],
		[Vector3(0.0, 4.10, -1.2), 0.85, -0.50, 5.5, 0.14, "crystal_jade"],
	]
	for spec in mote_specs:
		var mote := MeshInstance3D.new()
		mote.name = "AltarSpiritMote"
		mote.mesh = mote_mesh
		mote.material_override = _mats[spec[5]]
		var center: Vector3 = spec[0]
		var rad: float = float(spec[1])
		var phase: float = float(spec[3])
		mote.position = Vector3(center.x + cos(phase) * rad, center.y, center.z + sin(phase) * rad)
		root.add_child(mote)
		_altar_motes.append({
			"node": mote,
			"center": center,
			"radius": rad,
			"speed": float(spec[2]),
			"phase": phase,
			"bob_amp": float(spec[4]),
		})

	_add_omni_light(root, Vector3(0.0, 3.4, 0.2), Color(1.0, 0.72, 0.26), 19.0, 1.65)
	_add_omni_light(root, Vector3(0.0, 4.2, -1.2), Color(0.28, 0.90, 0.70), 14.0, 1.15)

	var body := StaticBody3D.new()
	body.name = "BuildingCollider_inheritance_altar"
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_add_box_collider(body, Vector3(0.0, 1.8, -1.1), Vector3(2.8, 3.8, 2.2), Vector3.ZERO)

	buildings_meta.append({
		"id": "inheritance_altar",
		"label": "Đài Truyền Thừa Hoa Tửu",
		"interact": "inheritance_altar",
		"pos": pos,
		"radius": 4.5
	})

# ---------------------------------------------------------------------------
# Sanctum Steps, Glowing Crystal Pillars, Monoliths & Cavern Cliffs
# ---------------------------------------------------------------------------

func _build_sanctum_architecture() -> void:
	var holder := Node3D.new()
	holder.name = "SanctumArchitecture"
	add_child(holder)

	# Carved grand stair treads rising along central avenue from z = -12 to z = -18
	var steps: int = 8
	for i in range(steps):
		var t: float = float(i) / float(steps - 1)
		var sz: float = lerpf(-12.2, -17.8, t)
		var sy: float = get_terrain_height(0.0, sz)
		_add_box_mesh(holder, Vector3(0.0, sy - 0.08, sz), Vector3(9.4, 0.28, 0.95), _mats["stone_carved"])
		# Stepped jade cheek-walls & low balusters framing stair edges without mesh overlap
		for side_x in [-4.9, 4.9]:
			_add_box_mesh(holder, Vector3(side_x, sy + 0.16, sz), Vector3(0.38, 0.56, 0.80), _mats["stone_jade"])
			if i == 0 or i == steps - 1:
				_add_box_mesh(holder, Vector3(side_x, sy + 0.56, sz), Vector3(0.50, 0.24, 0.50), _mats["stone_carved"])

	# Twin sanctum guardian arch pillars at stair crest (z = -18, x = +/- 6.2)
	for sx in [-6.2, 6.2]:
		var py: float = get_terrain_height(sx, -18.0)
		_add_box_mesh(holder, Vector3(sx, py + 0.3, -18.0), Vector3(1.85, 0.6, 1.85), _mats["basalt"])
		_add_box_mesh(holder, Vector3(sx, py + 2.4, -18.0), Vector3(1.4, 4.8, 1.4), _mats["stone_jade"])
		_add_box_mesh(holder, Vector3(sx, py + 5.0, -18.0), Vector3(1.9, 0.45, 1.9), _mats["stone_carved"])
		_add_box_mesh(holder, Vector3(sx, py + 5.32, -18.0), Vector3(2.2, 0.24, 2.2), _mats["stone_jade"])
		_add_sphere_mesh(holder, Vector3(sx, py + 5.75, -18.0), 0.38, _mats["crystal_amber"])
		_add_omni_light(holder, Vector3(sx, py + 5.6, -18.0), Color(1.0, 0.68, 0.22), 14.0, 1.1)
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		holder.add_child(body)
		_add_box_collider(body, Vector3(sx, py + 2.5, -18.0), Vector3(1.5, 5.2, 1.5), Vector3.ZERO)

	# Sanctum boss arena lighting (dry stone clearing centered at (0, -20))
	_add_omni_light(holder, Vector3(0.0, 6.5, -20.0), Color(0.40, 0.88, 0.72), 24.0, 1.25)

	# Central avenue braziers leading north
	for bz in [24.0, 14.0, 4.0, -6.0]:
		for bx in [-4.8, 4.8]:
			var by: float = get_terrain_height(bx, bz)
			_add_cyl_mesh(holder, Vector3(bx, by + 0.65, bz), 0.26, 0.34, 1.3, _mats["stone_carved"])
			_add_sphere_mesh(holder, Vector3(bx, by + 1.45, bz), 0.22, _mats["brazier_glow"])
		_add_omni_light(holder, Vector3(0.0, get_terrain_height(0.0, bz) + 2.4, bz), Color(0.98, 0.72, 0.30), 14.0, 0.85)

func _build_cavern_crystals_and_monoliths() -> void:
	var holder := Node3D.new()
	holder.name = "CrystalsAndMonoliths"
	add_child(holder)

	# Tall luminous jade & amber crystal clusters flanking the cavern (keeping camera FOV clear)
	var crystal_spots: Array[Array] = [
		[-22.0, 24.0, true, 1.25],
		[22.0, 24.0, false, 1.25],
		[-36.0, 16.0, false, 1.45],
		[36.0, 16.0, true, 1.45],
		[-37.0, -2.0, true, 1.55],
		[37.0, -2.0, false, 1.55],
		[-24.0, -22.0, true, 1.35],
		[24.0, -22.0, false, 1.35],
		[-35.0, -32.0, false, 1.60],
		[35.0, -32.0, true, 1.60],
		[-11.0, -34.0, true, 1.15],
		[11.0, -34.0, true, 1.15]
	]
	for sp in crystal_spots:
		var cx: float = float(sp[0])
		var cz: float = float(sp[1])
		var is_jade: bool = bool(sp[2])
		var scl: float = float(sp[3])
		_create_crystal_pillar(holder, Vector3(cx, get_terrain_height(cx, cz), cz), is_jade, scl)

	# Ancient carved stone monoliths with luminous rune strips
	var monoliths: Array[Array] = [
		[-8.5, 22.0, 0.25],
		[8.5, 22.0, -0.25],
		[-22.5, 4.0, 0.55],
		[22.5, 4.0, -0.55],
		[-22.5, -12.0, 0.35],
		[22.5, -12.0, -0.35],
		[-15.0, -30.0, 0.45],
		[15.0, -30.0, -0.45]
	]
	for mn in monoliths:
		var mx: float = float(mn[0])
		var mz: float = float(mn[1])
		_create_carved_monolith(holder, Vector3(mx, get_terrain_height(mx, mz), mz), float(mn[2]))

	# Scattered basalt boulders along cavern sides
	var boulders: Array[Array] = [
		[-26.0, 28.0, 1.5], [26.0, 28.0, 1.6],
		[-38.0, 26.0, 2.0], [38.0, 26.0, 1.8],
		[-39.0, -20.0, 2.1], [39.0, -20.0, 2.0],
		[-22.0, 34.0, 1.4], [22.0, 34.0, 1.5]
	]
	for b in boulders:
		var bx: float = float(b[0])
		var bz: float = float(b[1])
		_create_boulder(holder, Vector3(bx, get_terrain_height(bx, bz), bz), float(b[2]))

	# Side chamber alcoves & amber wine-jar clusters
	var chambers: Array[Array] = [
		[-37.5, 10.0, PI * 0.5],
		[37.5, 8.0, -PI * 0.5],
		[-37.5, -14.0, PI * 0.5],
		[37.5, -14.0, -PI * 0.5]
	]
	for ch in chambers:
		var chx: float = float(ch[0])
		var chz: float = float(ch[1])
		var ch_rot: float = float(ch[2])
		var chy: float = get_terrain_height(chx, chz)
		_spawn_packed_model(holder, "res://assets/models3d/ruins/MR_Alcove.gltf", Vector3(chx, chy + 0.55, chz), ch_rot, Vector3(0.58, 0.58, 0.58))
		var inward_x: float = chx + (-2.4 if chx > 0.0 else 2.4)
		_create_wine_jar_cluster(holder, Vector3(inward_x, get_terrain_height(inward_x, chz), chz))

func _is_cavern_airspace_clear(pos: Vector3, half_ext: Vector3) -> bool:
	var min_x: float = pos.x - half_ext.x
	var max_x: float = pos.x + half_ext.x
	var min_y: float = pos.y - half_ext.y
	var max_y: float = pos.y + half_ext.y
	var min_z: float = pos.z - half_ext.z
	var max_z: float = pos.z + half_ext.z
	# Playable airspace: |x| < 42.5, |z| < 42.5, y < 12.0
	if max_x > -42.5 and min_x < 42.5 and max_z > -42.5 and min_z < 42.5 and min_y < 12.0:
		return false
	# South-side flight camera corridor: y in [14.0, 26.0] for z in [-35.0, +56.0], |x| < 46.0
	if max_x > -46.0 and min_x < 46.0 and max_z > -35.0 and min_z < 56.0 and max_y > 14.0 and min_y < 26.0:
		return false
	return true

func _build_perimeter_cavern_cliffs() -> void:
	var holder := Node3D.new()
	holder.name = "PerimeterCavernCliffs"
	add_child(holder)

	# Massive obsidian cliff pillars, stalagmites & rim stalactites around +/- 48..68
	# strictly respecting playable airspace and south-side flight camera corridor
	for i in range(60):
		var ang: float = float(i) * TAU / 60.0
		var r: float = 49.0 + _rng.randf_range(0.0, 17.0)
		var cx: float = clampf(cos(ang) * r * 1.15, -67.0, 67.0)
		var cz: float = clampf(sin(ang) * r * 1.15, -67.0, 67.0)
		if absf(cx) < 47.0 and absf(cz) < 47.0:
			continue
		var cy: float = get_terrain_height(cx, cz)
		var sx: float = _rng.randf_range(5.0, 10.5)
		var sy: float = _rng.randf_range(9.0, 17.0)
		var sz: float = _rng.randf_range(5.0, 10.5)
		var rock_pos := Vector3(cx, cy + sy * 0.25, cz)
		var r_xz: float = maxf(sx, sz) * 0.72
		if _is_cavern_airspace_clear(rock_pos, Vector3(r_xz, sy * 0.65, r_xz)):
			_add_box_mesh(holder, rock_pos, Vector3(sx, sy, sz), _mats["obsidian"], Vector3(_rng.randf_range(-0.15, 0.15), _rng.randf_range(0.0, TAU), _rng.randf_range(-0.15, 0.15)))

		# Rim stalactites and glowing mineral veins along east/west/north cavern cliff crown
		if i % 3 == 0:
			var stal_x: float = clampf(cx * 0.96, -56.0, 56.0)
			var stal_z: float = clampf(cz * 0.96, -56.0, 56.0)
			var stal_pos := Vector3(stal_x, cy + 9.5, stal_z)
			if _is_cavern_airspace_clear(stal_pos, Vector3(1.6, 3.3, 1.6)):
				_add_cyl_mesh(holder, stal_pos, 1.4, 0.08, 6.2, _mats["basalt"], Vector3.ZERO, 6)
			if i % 6 == 0:
				var vein_pos := Vector3(stal_x * 0.98, cy + 4.0, stal_z * 0.98)
				if _is_cavern_airspace_clear(vein_pos, Vector3(1.1, 2.3, 1.1)):
					_add_cyl_mesh(holder, vein_pos, 0.12, 0.95, 4.4, _mats["crystal_jade"] if (i % 12 == 0) else _mats["crystal_amber"], Vector3.ZERO, 6)

# ---------------------------------------------------------------------------
# Exposed Metadata for Main3D & MiniMap
# ---------------------------------------------------------------------------

func _populate_npcs_metadata() -> void:
	npcs_meta.clear()

func _populate_enemies_metadata() -> void:
	enemy_spawns_meta.clear()
	var boss_pos := Vector3(0.0, get_terrain_height(0.0, -20.0), -20.0)
	enemy_spawns_meta.append({
		"id": "boss_hoa_tuu_khoi_loi",
		"name": "Hoa Tửu Khôi Lỗi Vương",
		"kind": "boss",
		"pos": boss_pos,
		"hp": 260.0,
		"is_boss": true,
		"is_boar_boss": false,
		"mini_boss": false,
		"arena_center": boss_pos,
		"arena_radius": 16.0
	})

	var mob_defs: Array[Array] = [
		["cavern_wolf_0", "Ám Động Cuồng Lang", "crazy_wolf", -28.0, 10.0, 54.0, 10.0],
		["cavern_wolf_1", "Tửu Hương Cuồng Lang", "crazy_wolf", 28.0, 8.0, 54.0, 10.0],
		["cavern_boar_0", "Thạch Bì Sơn Trư", "boar", -29.0, -14.0, 68.0, 10.0],
		["cavern_boar_1", "Huyền Thạch Trư", "boar", 29.0, -14.0, 68.0, 10.0]
	]
	for m in mob_defs:
		var mx: float = float(m[3])
		var mz: float = float(m[4])
		var mpos := Vector3(mx, get_walkable_height(mx, mz), mz)
		enemy_spawns_meta.append({
			"id": str(m[0]),
			"name": str(m[1]),
			"kind": str(m[2]),
			"pos": mpos,
			"hp": float(m[5]),
			"is_boss": false,
			"is_boar_boss": false,
			"mini_boss": false,
			"arena_center": mpos,
			"arena_radius": float(m[6])
		})

func _populate_resources_metadata() -> void:
	resources_meta.clear()
	var res_defs: Array[Array] = [
		["cavern_ore_0", "ore", true, -34.0, 22.0],
		["cavern_ore_1", "ore", true, 34.0, 22.0],
		["cavern_crystal_0", "crystal", true, -32.0, -26.0],
		["cavern_clue_0", "clue", true, 32.0, -26.0],
		["cavern_clue_1", "clue", true, 6.5, -28.0],
		["cavern_herb_0", "herb", true, -7.0, 2.0]
	]
	for r in res_defs:
		var rx: float = float(r[3])
		var rz: float = float(r[4])
		resources_meta.append({
			"id": str(r[0]),
			"kind": str(r[1]),
			"rare": bool(r[2]),
			"pos": Vector3(rx, get_walkable_height(rx, rz), rz)
		})

# ---------------------------------------------------------------------------
# Reusable Cavern Prop & Geometry Helpers
# ---------------------------------------------------------------------------

func _create_crystal_pillar(parent: Node3D, pos: Vector3, is_jade: bool, scl: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * scl
	parent.add_child(root)

	var mat: Material = _mats["crystal_jade"] if is_jade else _mats["crystal_amber"]
	_add_cyl_mesh(root, Vector3(0.0, 0.35, 0.0), 1.0, 1.28, 0.7, _mats["basalt"], Vector3.ZERO, 6)
	_add_cyl_mesh(root, Vector3(0.0, 2.4, 0.0), 0.10, 0.68, 4.3, mat, Vector3.ZERO, 6)
	_add_cyl_mesh(root, Vector3(0.65, 1.5, 0.35), 0.06, 0.38, 2.7, mat, Vector3(0.18, 0.0, -0.28), 6)
	_add_cyl_mesh(root, Vector3(-0.55, 1.3, -0.30), 0.06, 0.34, 2.3, mat, Vector3(-0.20, 0.0, 0.26), 6)
	_add_cyl_mesh(root, Vector3(0.25, 1.0, -0.55), 0.05, 0.26, 1.8, mat, Vector3(-0.26, 0.0, -0.18), 6)
	var glow_col: Color = Color(0.26, 0.92, 0.70) if is_jade else Color(1.0, 0.68, 0.22)
	_add_omni_light(root, Vector3(0.0, 2.8, 0.0), glow_col, 11.5, 0.85)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_add_cyl_collider(body, Vector3(0.0, 2.0, 0.0), 0.95, 4.0)

func _create_carved_monolith(parent: Node3D, pos: Vector3, rot_y: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	_add_box_mesh(root, Vector3(0.0, 0.25, 0.0), Vector3(1.95, 0.5, 1.45), _mats["basalt"])
	_add_box_mesh(root, Vector3(0.0, 2.1, 0.0), Vector3(1.3, 3.4, 0.8), _mats["stone_carved"])
	_add_box_mesh(root, Vector3(0.0, 3.9, 0.0), Vector3(1.65, 0.32, 1.10), _mats["stone_jade"])
	_add_box_mesh(root, Vector3(0.0, 2.2, 0.43), Vector3(0.24, 2.2, 0.08), _mats["crystal_jade"])
	_add_box_mesh(root, Vector3(0.0, 2.2, -0.43), Vector3(0.24, 2.2, 0.08), _mats["crystal_jade"])

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_add_box_collider(body, Vector3(0.0, 1.9, 0.0), Vector3(1.5, 3.8, 1.0), Vector3.ZERO)

func _create_boulder(parent: Node3D, pos: Vector3, radius: float) -> void:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)

	_add_cyl_mesh(root, Vector3(0.0, radius * 0.42, 0.0), radius * 0.46, radius * 1.06, radius * 1.02, _mats["basalt"], Vector3(0.14, 0.25, -0.10), 5)
	_add_cyl_mesh(root, Vector3(radius * 0.64, radius * 0.24, radius * 0.24), radius * 0.24, radius * 0.58, radius * 0.66, _mats["obsidian"], Vector3(-0.20, 0.90, 0.22), 5)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_add_cyl_collider(body, Vector3(0.0, radius * 0.55, 0.0), radius * 1.02, maxf(2.2, radius * 1.4))

func _add_box_mesh(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> void:
	var m := BoxMesh.new()
	m.size = size
	var inst := MeshInstance3D.new()
	inst.mesh = m
	inst.material_override = mat
	inst.position = pos
	inst.rotation = rot
	parent.add_child(inst)

func _add_cyl_mesh(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, height: float, mat: Material, rot: Vector3 = Vector3.ZERO, segs: int = 8) -> void:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = height
	m.radial_segments = segs
	var inst := MeshInstance3D.new()
	inst.mesh = m
	inst.material_override = mat
	inst.position = pos
	inst.rotation = rot
	parent.add_child(inst)

func _add_sphere_mesh(parent: Node3D, pos: Vector3, radius: float, mat: Material, scl: Vector3 = Vector3.ONE) -> void:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 10
	m.rings = 6
	var inst := MeshInstance3D.new()
	inst.mesh = m
	inst.material_override = mat
	inst.position = pos
	inst.scale = scl
	parent.add_child(inst)

func _add_omni_light(parent: Node3D, pos: Vector3, col: Color, rng: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = col
	light.omni_range = rng
	light.light_energy = energy
	light.shadow_enabled = false
	parent.add_child(light)

func _spawn_packed_model(parent: Node3D, path: String, pos: Vector3, rot_y: float, scale_vec: Vector3) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation.y = rot_y
	inst.scale = scale_vec
	parent.add_child(inst)
	return inst

func _create_wine_jar_cluster(parent: Node3D, pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	for j in [Vector3(-0.45, 0.0, -0.35), Vector3(0.45, 0.0, 0.25), Vector3(-0.15, 0.0, 0.55)]:
		_add_cyl_mesh(root, j + Vector3(0.0, 0.32, 0.0), 0.20, 0.28, 0.64, _mats["wine_jar"])
		_add_sphere_mesh(root, j + Vector3(0.0, 0.56, 0.0), 0.22, _mats["wine_jar"])
		_add_cyl_mesh(root, j + Vector3(0.0, 0.74, 0.0), 0.12, 0.10, 0.12, _mats["crystal_amber"])
	_add_omni_light(root, Vector3(0.0, 1.15, 0.0), Color(0.98, 0.68, 0.22), 7.5, 0.65)

func _add_box_collider(body: StaticBody3D, pos: Vector3, size: Vector3, rot: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	col.rotation = rot
	body.add_child(col)

func _add_cyl_collider(body: StaticBody3D, pos: Vector3, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	body.add_child(col)
