extends Node3D
class_name OpenWorld3D

const WORLD_HALF: float = 105.0
const BOUNDARY_WALL_POS: float = 103.0
const MESH_HALF: float = 165.0
const GRID_STEP: float = 2.0
const WATER_LEVEL: float = 0.15
const RIVER_HALF_WIDTH: float = 5.5
const BRIDGE_Z_NORTH: float = -18.0
const BRIDGE_Z_SOUTH: float = 22.0
const BRIDGE_HALF_LEN_X: float = 8.5
const BRIDGE_HALF_WIDTH_Z: float = 2.6

var buildings_meta: Array[Dictionary] = []
var npcs_meta: Array[Dictionary] = []
var enemy_spawns_meta: Array[Dictionary] = []
var resources_meta: Array[Dictionary] = []
var map_id: String = "co_nguyet_trai"
var map_data: Dictionary = {"name": "Cổ Nguyệt Sơn Trại · Thanh Mao Sơn"}

var _water_material: StandardMaterial3D = null
var _water_time: float = 0.0
var _mist_nodes: Array[Node3D] = []
var _mats: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 20260417
	_init_materials()
	_build_environment_and_lighting()
	_build_terrain_mesh()
	_build_river_water()
	_build_boundary_walls()
	_build_bridges()
	_build_village_zone()
	_build_outpost_and_east_zone()
	_build_market_and_west_zone()
	_build_mountain_and_summit_zone()
	_build_perimeter_cliffs_and_forest()
	_build_mist_drifts()
	_populate_npcs_metadata()
	_populate_enemies_metadata()
	_populate_resources_metadata()

func _process(delta: float) -> void:
	_water_time += delta
	if _water_material != null:
		_water_material.uv1_offset = Vector3(sin(_water_time * 0.35) * 0.08, _water_time * 0.22, 0.0)
	for i in range(_mist_nodes.size()):
		var mist: Node3D = _mist_nodes[i]
		if is_instance_valid(mist):
			mist.position.x += sin(_water_time * 0.22 + float(i) * 1.1) * delta * 0.32

# ---------------------------------------------------------------------------
# Pure Analytical Terrain, River, Bridge, Zone & Biome Color Queries
# ---------------------------------------------------------------------------

static func _smooth_step(edge0: float, edge1: float, x: float) -> float:
	if is_equal_approx(edge0, edge1):
		return 0.0 if x < edge0 else 1.0
	var t: float = clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func get_river_center_x(z: float) -> float:
	return 56.0 + sin(z * 0.055) * 14.0

static func get_mountain_trail_x(z: float) -> float:
	if z >= -30.0:
		return sin(clampf(z, -30.0, 14.0) * 0.12) * 2.2
	var entry_blend: float = _smooth_step(-30.0, -40.0, z)
	var summit_blend: float = 1.0 - _smooth_step(-64.0, -74.0, z)
	return sin((z + 30.0) * 0.115) * 16.0 * entry_blend * summit_blend

func is_on_bridge(x: float, z: float) -> bool:
	var cx_south: float = get_river_center_x(BRIDGE_Z_SOUTH)
	if absf(z - BRIDGE_Z_SOUTH) <= BRIDGE_HALF_WIDTH_Z and absf(x - cx_south) <= BRIDGE_HALF_LEN_X:
		return true
	var cx_north: float = get_river_center_x(BRIDGE_Z_NORTH)
	if absf(z - BRIDGE_Z_NORTH) <= BRIDGE_HALF_WIDTH_Z and absf(x - cx_north) <= BRIDGE_HALF_LEN_X:
		return true
	return false

func is_water_at(x: float, z: float) -> bool:
	return is_water_blocked(x, z, false)

func allows_aerial() -> bool:
	return true

func is_walkable_world(where: Variant, traversal_mode: String = "ground") -> bool:
	var wx: float = where.x if where is Vector3 else float(where.x)
	var wz: float = where.z if where is Vector3 else float(where.y)
	if absf(wx) > 101.0 or absf(wz) > 101.0:
		return false
	return not is_water_blocked(wx, wz, traversal_mode != "ground")

func spawn_point(_entry: String = "start") -> Vector3:
	return Vector3(0.0, get_walkable_height(0.0, 34.0), 34.0)

func is_water_blocked(x: float, z: float, airborne: bool) -> bool:
	if airborne:
		return false
	if is_on_bridge(x, z):
		return false
	if z < -54.0 or z > 94.0:
		return false
	var dist_r: float = absf(x - get_river_center_x(z))
	if dist_r <= RIVER_HALF_WIDTH and get_terrain_height(x, z) < WATER_LEVEL - 0.03:
		return true
	return false

func get_bridge_deck_height(x: float, z: float) -> float:
	var bz: float = BRIDGE_Z_SOUTH if absf(z - BRIDGE_Z_SOUTH) <= BRIDGE_HALF_WIDTH_Z else BRIDGE_Z_NORTH
	var cx: float = get_river_center_x(bz)
	var y_west: float = get_terrain_height(cx - BRIDGE_HALF_LEN_X, bz)
	var y_east: float = get_terrain_height(cx + BRIDGE_HALF_LEN_X, bz)
	var base_y: float = maxf(y_west, y_east) + 0.08
	var t: float = clampf((x - (cx - BRIDGE_HALF_LEN_X)) / (BRIDGE_HALF_LEN_X * 2.0), 0.0, 1.0)
	return base_y + sin(t * PI) * 0.85

func get_walkable_height(x: float, z: float) -> float:
	if is_on_bridge(x, z):
		return get_bridge_deck_height(x, z)
	return get_terrain_height(x, z)

func get_terrain_height(x: float, z: float) -> float:
	var organic: float = 0.25 * sin(x * 0.044) * cos(z * 0.041)
	organic += 0.14 * sin((x + z) * 0.082)
	organic += 0.07 * cos((x - z) * 0.125)
	var h: float = 0.65 + organic

	# 1. Co Nguyet Son Trai elevated plateau around (0, 42)
	var d_village: float = Vector2(x, z - 42.0).length()
	var w_village: float = 1.0 - _smooth_step(31.5, 42.5, d_village)
	h = lerpf(h, 1.40, w_village)

	# 2. East & West village exit ramps
	var w_east_ramp_a: float = (1.0 - _smooth_step(4.5, 11.0, absf(z - 46.0))) * _smooth_step(24.0, 32.0, x) * (1.0 - _smooth_step(34.0, 42.0, x))
	var w_east_ramp_b: float = (1.0 - _smooth_step(4.0, 10.0, absf(z - 22.0))) * _smooth_step(22.0, 30.0, x) * (1.0 - _smooth_step(36.0, 44.0, x))
	var east_ramp_h: float = lerpf(1.40, 0.62, _smooth_step(25.0, 39.0, x))
	h = lerpf(h, east_ramp_h, clampf(w_east_ramp_a + w_east_ramp_b, 0.0, 1.0))

	var w_west_ramp: float = (1.0 - _smooth_step(4.5, 11.0, absf(z - 48.0))) * _smooth_step(-44.0, -34.0, x) * (1.0 - _smooth_step(-32.0, -24.0, x))
	var west_ramp_h: float = lerpf(1.40, 0.72, _smooth_step(-24.0, -40.0, x))
	h = lerpf(h, west_ramp_h, w_west_ramp)

	# 3. Northern avenue & Nui Thanh Mao ascent (z < -24 -> summit y = 5.5 at (0, -76))
	var trail_x: float = get_mountain_trail_x(z)
	var dist_trail: float = absf(x - trail_x)
	var w_north_gate: float = (1.0 - _smooth_step(4.5, 11.0, dist_trail)) * _smooth_step(-32.0, -24.0, z) * (1.0 - _smooth_step(10.0, 22.0, z))
	h = lerpf(h, 1.40, w_north_gate)

	if z < -24.0:
		var ascent_t: float = _smooth_step(-25.0, -74.0, z)
		var mtn_h: float = lerpf(0.75, 5.50, ascent_t)
		var d_summit: float = Vector2(x, z + 76.0).length()
		var w_summit: float = 1.0 - _smooth_step(16.5, 25.0, d_summit)
		var w_trail: float = 1.0 - _smooth_step(4.2, 10.5, dist_trail)

		# Flanking craggy mountain ridges outside trail and summit arena
		var flank_mask: float = _smooth_step(8.0, 22.0, dist_trail) * _smooth_step(17.5, 29.0, d_summit)
		var flank_lift: float = (1.2 + 1.6 * sin(x * 0.09) * cos(z * 0.09) + 0.9 * absf(sin(x * 0.14 + z * 0.11))) * flank_mask * ascent_t
		# Keep wolf/pine pass on the west side (-68, -12) smooth into (-35, -35)
		var west_pass_damp: float = 1.0 - (1.0 - _smooth_step(-32.0, -48.0, z)) * _smooth_step(-28.0, -52.0, x)
		flank_lift *= (1.0 - 0.55 * (1.0 - west_pass_damp))

		var mountain_target: float = mtn_h + flank_lift + organic * 0.35
		mountain_target = lerpf(mountain_target, lerpf(1.40, 5.50, ascent_t), w_trail * (1.0 - _smooth_step(-76.0, -82.0, z)))
		mountain_target = lerpf(mountain_target, 5.50, w_summit)

		# Deep cave apron at (0, -96)
		var w_cave_apron: float = (1.0 - _smooth_step(4.5, 9.5, absf(x))) * _smooth_step(-99.0, -94.0, z) * (1.0 - _smooth_step(-88.0, -76.0, z))
		mountain_target = lerpf(mountain_target, 5.50, w_cave_apron)

		var w_mtn_blend: float = _smooth_step(-24.0, -34.0, z)
		h = lerpf(h, mountain_target, w_mtn_blend)

	# 4. Cuong Lang Vuong ambush clearing at (-68, -12) & market road in duoi_chan_nui
	var d_wolf_boss: float = Vector2(x + 68.0, z + 12.0).length()
	var w_wolf_boss: float = 1.0 - _smooth_step(11.0, 19.0, d_wolf_boss)
	h = lerpf(h, 1.35, w_wolf_boss)

	var w_market_pad: float = (1.0 - _smooth_step(10.0, 18.0, absf(x + 47.0))) * _smooth_step(16.0, 24.0, z) * (1.0 - _smooth_step(68.0, 78.0, z))
	h = lerpf(h, 0.72, w_market_pad * 0.85)

	# 5. Ngoai Trai river carving & Boar Boss clearing at (76, 10)
	if z >= -58.0 and z <= 96.0:
		var r_cx: float = get_river_center_x(z)
		var dist_r: float = absf(x - r_cx)
		var bank_w: float = (1.0 - _smooth_step(6.2, 12.5, dist_r)) * _smooth_step(-56.0, -44.0, z) * (1.0 - _smooth_step(86.0, 95.0, z))
		h = lerpf(h, 0.56, bank_w * 0.78)
		var carve_w: float = (1.0 - _smooth_step(2.4, 7.2, dist_r)) * _smooth_step(-54.0, -44.0, z) * (1.0 - _smooth_step(86.0, 94.0, z))
		h = lerpf(h, -0.90, carve_w)

	var d_boar_boss: float = Vector2(x - 76.0, z - 10.0).length()
	var w_boar_boss: float = 1.0 - _smooth_step(8.0, 14.0, d_boar_boss)
	h = lerpf(h, 0.76, w_boar_boss)

	# 6. Outer perimeter misty mountain cliffs beyond +/- 103
	var edge_x: float = maxf(0.0, absf(x) - 103.0)
	var edge_z: float = maxf(0.0, absf(z) - 103.0)
	var edge_dist: float = maxf(edge_x, edge_z)
	if edge_dist > 0.0:
		var cliff_rise: float = edge_dist * 0.44 + pow(edge_dist / 28.0, 1.45) * 6.0
		var ridge_noise: float = (1.8 * absf(sin(x * 0.095 + z * 0.065)) + 1.1 * cos(x * 0.16 - z * 0.14)) * _smooth_step(2.0, 16.0, edge_dist)
		h += cliff_rise + ridge_noise

	# Northern cliff wall directly behind Hang sau Hoa Tuu (z < -97.5)
	if z < -96.5:
		var cave_back: float = -96.5 - z
		var cave_arch_gap: float = _smooth_step(3.2, 7.0, absf(x))
		h += cave_back * (0.55 + 0.55 * cave_arch_gap)

	return h

func get_zone_at(pos: Vector3) -> Dictionary:
	var d_village: float = Vector2(pos.x, pos.z - 42.0).length()
	if d_village <= 34.5:
		return {"id": "co_nguyet_trai", "name": "Cổ Nguyệt Sơn Trại"}
	if pos.z < -30.0:
		return {"id": "nui_thanh_mao", "name": "Núi Thanh Mao · Đỉnh Bách Thú"}
	if pos.x >= 0.0:
		return {"id": "ngoai_trai", "name": "Ngoại Trại · Khe Suối Thanh Trúc"}
	return {"id": "duoi_chan_nui", "name": "Chợ Dưới Chân Núi"}

func _get_road_weight(x: float, z: float) -> float:
	# Curved central village plaza & paths
	var d_plaza: float = Vector2(x, z - 42.0).length()
	var w_plaza: float = 1.0 - _smooth_step(9.0, 13.5, d_plaza)
	var w_ring: float = (1.0 - _smooth_step(1.8, 3.6, absf(d_plaza - 21.0))) * (1.0 - _smooth_step(30.0, 34.0, d_plaza))

	# North-south village main avenue (x=0, z in [12, 72])
	var w_ns_ave: float = (1.0 - _smooth_step(2.4, 4.2, absf(x))) * _smooth_step(10.0, 14.0, z) * (1.0 - _smooth_step(69.0, 74.0, z))
	# East-west village cross street (z=42, x in [-30, 36])
	var w_ew_ave: float = (1.0 - _smooth_step(2.2, 4.0, absf(z - 42.0))) * _smooth_step(-32.0, -26.0, x) * (1.0 - _smooth_step(32.0, 38.0, x))

	# East road from village -> outpost -> Bridge 1 & Bridge 2
	var w_east_br1: float = (1.0 - _smooth_step(2.0, 3.8, absf(z - BRIDGE_Z_SOUTH))) * _smooth_step(20.0, 26.0, x) * (1.0 - _smooth_step(84.0, 92.0, x))
	var w_east_join: float = (1.0 - _smooth_step(2.0, 3.8, absf(x - 34.0))) * _smooth_step(20.0, 24.0, z) * (1.0 - _smooth_step(46.0, 52.0, z))

	# West caravan trade road through duoi_chan_nui
	var road_west_x: float = -46.0 + sin(z * 0.065) * 6.5
	var w_west_road: float = (1.0 - _smooth_step(2.4, 4.4, absf(x - road_west_x))) * _smooth_step(-22.0, -14.0, z) * (1.0 - _smooth_step(82.0, 92.0, z))
	var w_west_link: float = (1.0 - _smooth_step(2.2, 4.0, absf(z - 46.0))) * _smooth_step(-48.0, -42.0, x) * (1.0 - _smooth_step(-24.0, -18.0, x))

	# Mountain switchback stone trail to summit
	var mtn_trail_x: float = get_mountain_trail_x(z)
	var w_mtn_trail: float = (1.0 - _smooth_step(2.2, 4.2, absf(x - mtn_trail_x))) * _smooth_step(-78.0, -72.0, z) * (1.0 - _smooth_step(10.0, 18.0, z))
	var w_summit_ring: float = 1.0 - _smooth_step(11.0, 15.0, Vector2(x, z + 76.0).length())

	return clampf(maxf(maxf(w_plaza, w_ring), maxf(maxf(w_ns_ave, w_ew_ave), maxf(maxf(w_east_br1, w_east_join), maxf(maxf(w_west_road, w_west_link), maxf(w_mtn_trail, w_summit_ring))))), 0.0, 1.0)

func get_biome_color_at(x: float, z: float) -> Color:
	var h: float = get_terrain_height(x, z)
	var eps: float = 1.0
	var hx: float = get_terrain_height(x + eps, z) - get_terrain_height(x - eps, z)
	var hz: float = get_terrain_height(x, z + eps) - get_terrain_height(x, z - eps)
	var normal: Vector3 = Vector3(-hx, 2.0 * eps, -hz).normalized()

	var zone_id: String = str(get_zone_at(Vector3(x, h, z)).get("id", "co_nguyet_trai"))
	var grass_col: Color = Color(0.27, 0.45, 0.24)
	var road_col: Color = Color(0.55, 0.52, 0.46)

	match zone_id:
		"co_nguyet_trai":
			grass_col = Color(0.28, 0.46, 0.25)
			road_col = Color(0.58, 0.55, 0.49)
		"ngoai_trai":
			grass_col = Color(0.21, 0.44, 0.23)
			road_col = Color(0.52, 0.47, 0.37)
		"duoi_chan_nui":
			var north_pine_t: float = _smooth_step(12.0, -8.0, z)
			grass_col = Color(0.35, 0.42, 0.21).lerp(Color(0.16, 0.25, 0.17), north_pine_t)
			road_col = Color(0.55, 0.45, 0.32)
		"nui_thanh_mao":
			var high_t: float = _smooth_step(1.6, 5.2, h)
			grass_col = Color(0.26, 0.38, 0.25).lerp(Color(0.34, 0.37, 0.32), high_t)
			road_col = Color(0.49, 0.48, 0.46)

	var col: Color = grass_col

	# Subtle mottled ground variation
	var patch: float = 0.5 + 0.5 * sin(x * 0.17) * cos(z * 0.19)
	col = col.lerp(col.darkened(0.14), patch * 0.35)

	# Roads & stone plazas
	var road_w: float = _get_road_weight(x, z)
	col = col.lerp(road_col, road_w)

	# Boar boss mud-stone clearing
	var d_boar: float = Vector2(x - 76.0, z - 10.0).length()
	var w_boar: float = 1.0 - _smooth_step(7.0, 12.5, d_boar)
	col = col.lerp(Color(0.38, 0.30, 0.23), w_boar * 0.85)

	# River gravel banks & wet riverbed
	if z >= -54.0 and z <= 94.0:
		var dist_r: float = absf(x - get_river_center_x(z))
		var w_bank: float = 1.0 - _smooth_step(5.4, 8.8, dist_r)
		col = col.lerp(Color(0.54, 0.49, 0.37), w_bank * 0.72)
		if h < WATER_LEVEL:
			var w_bed: float = _smooth_step(WATER_LEVEL, -0.5, h)
			col = col.lerp(Color(0.15, 0.29, 0.27), w_bed * 0.88)

	# Steep cliff rock blending
	var slope_rock: float = _smooth_step(0.86, 0.62, normal.y)
	col = col.lerp(Color(0.35, 0.36, 0.38), slope_rock)

	# High misty ridge granite
	if h > 7.5:
		col = col.lerp(Color(0.41, 0.43, 0.45), _smooth_step(7.5, 16.0, h) * 0.65)

	return col

# ---------------------------------------------------------------------------
# Materials, Environment & Lighting
# ---------------------------------------------------------------------------

func _make_mat(albedo: Color, rough: float = 0.85, metal: float = 0.0, emit: Color = Color.BLACK, emit_energy: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = rough
	mat.metallic = metal
	if emit_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emit
		mat.emission_energy_multiplier = emit_energy
	return mat

func _init_materials() -> void:
	_mats["plaster"] = _make_mat(Color(0.88, 0.83, 0.72), 0.90)
	_mats["plaster_warm"] = _make_mat(Color(0.83, 0.74, 0.60), 0.90)
	_mats["wood"] = _make_mat(Color(0.35, 0.21, 0.13), 0.82)
	_mats["wood_dark"] = _make_mat(Color(0.22, 0.13, 0.09), 0.85)
	_mats["pillar_red"] = _make_mat(Color(0.56, 0.17, 0.14), 0.65)
	_mats["roof_jade"] = _make_mat(Color(0.16, 0.28, 0.27), 0.68)
	_mats["roof_slate"] = _make_mat(Color(0.22, 0.24, 0.27), 0.72)
	_mats["roof_crimson"] = _make_mat(Color(0.46, 0.18, 0.15), 0.68)
	_mats["roof_thatch"] = _make_mat(Color(0.58, 0.46, 0.27), 0.92)
	_mats["stone"] = _make_mat(Color(0.50, 0.49, 0.45), 0.88)
	_mats["stone_dark"] = _make_mat(Color(0.31, 0.32, 0.34), 0.92)
	_mats["stone_moss"] = _make_mat(Color(0.34, 0.41, 0.31), 0.92)
	_mats["bamboo_stalk"] = _make_mat(Color(0.28, 0.48, 0.24), 0.65)
	_mats["bamboo_leaf"] = _make_mat(Color(0.22, 0.40, 0.21), 0.82)
	_mats["pine_leaf"] = _make_mat(Color(0.12, 0.24, 0.17), 0.88)
	_mats["broad_leaf"] = _make_mat(Color(0.19, 0.38, 0.20), 0.84)
	_mats["lantern_glow"] = _make_mat(Color(1.0, 0.82, 0.42), 0.30, 0.0, Color(1.0, 0.68, 0.22), 2.6)
	_mats["fire_glow"] = _make_mat(Color(1.0, 0.55, 0.16), 0.35, 0.0, Color(1.0, 0.42, 0.10), 3.0)
	_mats["cave_jade"] = _make_mat(Color(0.28, 0.85, 0.68), 0.25, 0.0, Color(0.22, 0.78, 0.60), 2.2)
	_mats["cloth_red"] = _make_mat(Color(0.68, 0.20, 0.16), 0.88)
	_mats["cloth_ochre"] = _make_mat(Color(0.76, 0.54, 0.20), 0.88)
	_mats["cloth_indigo"] = _make_mat(Color(0.22, 0.33, 0.50), 0.88)
	_mats["cloth_jade"] = _make_mat(Color(0.22, 0.48, 0.38), 0.88)
	_mats["gold_trim"] = _make_mat(Color(0.84, 0.68, 0.28), 0.35, 0.55)

func _build_environment_and_lighting() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.38, 0.50, 0.56)
	sky_mat.sky_horizon_color = Color(0.84, 0.85, 0.78)
	sky_mat.ground_bottom_color = Color(0.22, 0.26, 0.22)
	sky_mat.ground_horizon_color = Color(0.72, 0.74, 0.66)
	sky_mat.sun_angle_max = 26.0

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.72
	env.ambient_light_energy = 0.80
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.80, 0.83, 0.77)
	env.fog_light_energy = 0.88
	env.fog_density = 0.0052
	env.fog_sky_affect = 0.58
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 0.92

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_color = Color(1.0, 0.90, 0.74)
	sun.light_energy = 1.18
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 175.0
	sun.shadow_bias = 0.03
	sun.rotation = Vector3(-0.88, 0.58, 0.0)
	add_child(sun)

# ---------------------------------------------------------------------------
# Terrain ArrayMesh + Collision + Water Ribbon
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

	var eps: float = 1.0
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

	var terrain_mat := StandardMaterial3D.new()
	terrain_mat.vertex_color_use_as_albedo = true
	terrain_mat.roughness = 0.92
	terrain_mat.metallic = 0.0

	var terrain_inst := MeshInstance3D.new()
	terrain_inst.name = "TerrainMesh"
	terrain_inst.mesh = mesh
	terrain_inst.material_override = terrain_mat
	add_child(terrain_inst)
	terrain_inst.create_trimesh_collision()

func _build_river_water() -> void:
	var z_start: float = -54.0
	var z_end: float = 94.0
	var z_step: float = 2.0
	var rows: int = int(round((z_end - z_start) / z_step)) + 1
	var cols: int = 5
	var ribbon_half: float = 9.0

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	verts.resize(rows * cols)
	normals.resize(rows * cols)
	uvs.resize(rows * cols)
	indices.resize((rows - 1) * (cols - 1) * 6)

	for ir in range(rows):
		var z: float = z_start + float(ir) * z_step
		var cx: float = get_river_center_x(z)
		for ic in range(cols):
			var u: float = float(ic) / float(cols - 1)
			var x: float = cx + (u - 0.5) * 2.0 * ribbon_half
			var idx: int = ir * cols + ic
			verts[idx] = Vector3(x, WATER_LEVEL, z)
			normals[idx] = Vector3.UP
			uvs[idx] = Vector2(u * 2.0, (z - z_start) * 0.08)

	var ptr: int = 0
	for ir in range(rows - 1):
		for ic in range(cols - 1):
			var a: int = ir * cols + ic
			var b: int = a + 1
			var c: int = a + cols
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
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var water_mesh := ArrayMesh.new()
	water_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	# Procedural subtle water ripple texture (zero external dependencies)
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for py in range(64):
		for px in range(64):
			var fx: float = float(px) / 64.0 * TAU
			var fy: float = float(py) / 64.0 * TAU
			var wv: float = 0.5 + 0.25 * sin(fx * 2.0 + fy) + 0.25 * cos(fx - fy * 3.0)
			var c_val: float = lerpf(0.72, 1.0, wv)
			img.set_pixel(px, py, Color(c_val * 0.85, c_val, c_val, 1.0))
	var water_tex := ImageTexture.create_from_image(img)

	_water_material = StandardMaterial3D.new()
	_water_material.albedo_color = Color(0.15, 0.56, 0.62, 0.74)
	_water_material.albedo_texture = water_tex
	_water_material.uv1_scale = Vector3(2.5, 4.0, 1.0)
	_water_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water_material.roughness = 0.14
	_water_material.metallic = 0.12

	var water_inst := MeshInstance3D.new()
	water_inst.name = "RiverWater"
	water_inst.mesh = water_mesh
	water_inst.material_override = _water_material
	water_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_inst)

func _build_boundary_walls() -> void:
	var holder := Node3D.new()
	holder.name = "BoundaryWalls"
	add_child(holder)

	var wall_len: float = BOUNDARY_WALL_POS * 2.0 + 12.0
	var walls: Array[Array] = [
		["WallNorth", Vector3(0.0, 10.0, -BOUNDARY_WALL_POS - 2.0), Vector3(wall_len, 24.0, 4.0)],
		["WallSouth", Vector3(0.0, 10.0, BOUNDARY_WALL_POS + 2.0), Vector3(wall_len, 24.0, 4.0)],
		["WallEast", Vector3(BOUNDARY_WALL_POS + 2.0, 10.0, 0.0), Vector3(4.0, 24.0, wall_len)],
		["WallWest", Vector3(-BOUNDARY_WALL_POS - 2.0, 10.0, 0.0), Vector3(4.0, 24.0, wall_len)]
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
# Bridges
# ---------------------------------------------------------------------------

func _build_bridges() -> void:
	var holder := Node3D.new()
	holder.name = "Bridges"
	add_child(holder)
	_create_arched_bridge(holder, "SouthBridge", BRIDGE_Z_SOUTH)
	_create_arched_bridge(holder, "NorthBridge", BRIDGE_Z_NORTH)

func _create_arched_bridge(parent: Node3D, bridge_name: String, bz: float) -> void:
	var cx: float = get_river_center_x(bz)
	var y_west: float = get_terrain_height(cx - BRIDGE_HALF_LEN_X, bz)
	var y_east: float = get_terrain_height(cx + BRIDGE_HALF_LEN_X, bz)
	var base_y: float = maxf(y_west, y_east) + 0.08

	var root := Node3D.new()
	root.name = bridge_name
	root.position = Vector3(cx, base_y, bz)
	parent.add_child(root)

	# Visual arched timber & stone deck segments
	var segs: int = 11
	var total_len: float = BRIDGE_HALF_LEN_X * 2.0
	var seg_len: float = total_len / float(segs)
	for i in range(segs):
		var t: float = (float(i) + 0.5) / float(segs)
		var lx: float = -BRIDGE_HALF_LEN_X + t * total_len
		var ly: float = sin(t * PI) * 0.85
		var slope_angle: float = atan2(cos(t * PI) * PI * 0.85 / total_len, 1.0)
		var is_edge: bool = i == 0 or i == segs - 1
		_add_box_mesh(root, Vector3(lx, ly - 0.14, 0.0), Vector3(seg_len + 0.12, 0.28, 4.5), _mats["stone"] if is_edge else _mats["wood"], Vector3(0.0, 0.0, slope_angle))

	# Bridge piers down into riverbed
	for px in [-4.2, 4.2]:
		_add_box_mesh(root, Vector3(px, -1.1, 0.0), Vector3(1.1, 2.8, 4.7), _mats["stone_dark"])

	# Side railings & posts + glowing lanterns at ends
	for side_z in [-2.12, 2.12]:
		for i in range(6):
			var t_p: float = float(i) / 5.0
			var lx: float = -BRIDGE_HALF_LEN_X + 0.8 + t_p * (total_len - 1.6)
			var ly: float = sin(t_p * PI) * 0.85
			_add_box_mesh(root, Vector3(lx, ly + 0.45, side_z), Vector3(0.22, 0.95, 0.22), _mats["wood_dark"])
			if i == 0 or i == 5:
				_add_lantern_head(root, Vector3(lx, ly + 1.05, side_z), i == 0 and side_z > 0.0)
		_add_box_mesh(root, Vector3(0.0, 0.85, side_z), Vector3(total_len - 1.4, 0.14, 0.16), _mats["wood"])

	# Solid walkable StaticBody3D ramp/deck segments (west ramp, center flat, east ramp)
	var body := StaticBody3D.new()
	body.name = "BridgeDeckCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)

	_add_box_collider(body, Vector3(-5.5, 0.26, 0.0), Vector3(6.6, 0.36, 4.6), Vector3(0.0, 0.0, 0.135))
	_add_box_collider(body, Vector3(0.0, 0.68, 0.0), Vector3(5.6, 0.36, 4.6), Vector3.ZERO)
	_add_box_collider(body, Vector3(5.5, 0.26, 0.0), Vector3(6.6, 0.36, 4.6), Vector3(0.0, 0.0, -0.135))

# ---------------------------------------------------------------------------
# Zone 1: Co Nguyet Son Trai (Village Plateau)
# ---------------------------------------------------------------------------

func _build_village_zone() -> void:
	var holder := Node3D.new()
	holder.name = "CoNguyetSonTrai"
	add_child(holder)

	# Central Moon-Stone Clan Monument at (0, 42)
	var plaza_y: float = get_terrain_height(0.0, 42.0)
	var mono := Node3D.new()
	mono.name = "ClanPlazaMonument"
	mono.position = Vector3(0.0, plaza_y, 42.0)
	holder.add_child(mono)
	_add_cyl_mesh(mono, Vector3(0.0, 0.18, 0.0), 3.4, 3.8, 0.36, _mats["stone"])
	_add_cyl_mesh(mono, Vector3(0.0, 0.48, 0.0), 2.1, 2.5, 0.32, _mats["stone_dark"])
	_add_cyl_mesh(mono, Vector3(0.0, 1.55, 0.0), 0.45, 0.60, 2.0, _mats["stone"])
	_add_sphere_mesh(mono, Vector3(0.0, 2.85, 0.0), 0.55, _mats["cave_jade"])
	_add_omni_light(mono, Vector3(0.0, 3.4, 0.0), Color(0.75, 0.96, 0.88), 14.0, 0.85)
	var mono_body := StaticBody3D.new()
	mono_body.collision_layer = 1
	mono_body.collision_mask = 0
	mono.add_child(mono_body)
	_add_cyl_collider(mono_body, Vector3(0.0, 1.5, 0.0), 2.2, 3.4)

	# 6 Named Interactive Clan Buildings
	_build_traditional_building(holder, "academy", "Học đường", "academy", Vector3(0.0, get_terrain_height(0.0, 22.0), 22.0), Vector3(9.4, 4.2, 7.0), 0.0, _mats["roof_jade"], true, true, 4.8)
	_build_traditional_building(holder, "shrine", "Từ đường", "shrine", Vector3(-17.0, get_terrain_height(-17.0, 40.0), 40.0), Vector3(8.0, 4.0, 6.4), PI * 0.5, _mats["roof_crimson"], true, true, 4.4)
	_build_traditional_building(holder, "shop", "Tiệm Cổ Trùng", "shop", Vector3(17.0, get_terrain_height(17.0, 42.0), 42.0), Vector3(6.8, 3.3, 5.6), -PI * 0.5, _mats["roof_jade"], false, true, 4.0)
	_build_traditional_building(holder, "inn", "Quán trọ Trúc Thanh", "inn", Vector3(15.0, get_terrain_height(15.0, 60.0), 60.0), Vector3(7.6, 5.2, 6.2), -PI * 0.72, _mats["roof_crimson"], true, true, 4.4)
	_build_traditional_building(holder, "craft", "Xưởng luyện Cổ", "craft", Vector3(-16.0, get_terrain_height(-16.0, 60.0), 60.0), Vector3(7.2, 3.4, 5.8), PI * 0.72, _mats["roof_slate"], false, true, 4.2)
	_build_traditional_building(holder, "tea", "Trà lâu", "tea", Vector3(0.0, get_terrain_height(0.0, 72.0), 72.0), Vector3(7.2, 3.2, 5.6), PI, _mats["roof_jade"], false, true, 4.2)

	# Cozy Village Cottages
	var cottages: Array[Array] = [
		[Vector3(-15.0, 0.0, 23.0), Vector3(5.4, 2.8, 4.6), 0.25, "roof_slate"],
		[Vector3(15.0, 0.0, 24.0), Vector3(5.6, 2.9, 4.6), -0.25, "roof_jade"],
		[Vector3(-25.0, 0.0, 31.0), Vector3(5.2, 2.7, 4.4), 1.35, "roof_slate"],
		[Vector3(25.0, 0.0, 32.0), Vector3(5.2, 2.7, 4.4), -1.35, "roof_thatch"],
		[Vector3(-25.0, 0.0, 53.0), Vector3(5.5, 2.8, 4.6), 1.45, "roof_jade"],
		[Vector3(25.0, 0.0, 53.0), Vector3(5.5, 2.8, 4.6), -1.45, "roof_slate"],
		[Vector3(-11.0, 0.0, 71.0), Vector3(5.0, 2.7, 4.2), 2.75, "roof_thatch"],
		[Vector3(11.0, 0.0, 71.0), Vector3(5.0, 2.7, 4.2), -2.75, "roof_slate"],
		[Vector3(-9.0, 0.0, 14.0), Vector3(4.8, 2.6, 4.0), 0.10, "roof_jade"],
		[Vector3(9.0, 0.0, 14.0), Vector3(4.8, 2.6, 4.0), -0.10, "roof_slate"]
	]
	for idx in range(cottages.size()):
		var c: Array = cottages[idx]
		var p: Vector3 = c[0]
		p.y = get_terrain_height(p.x, p.z)
		_build_traditional_building(holder, "cottage_%d" % idx, "", "", p, c[1], c[2], _mats[c[3]], false, false, 0.0)

	# Village Lantern Posts & Wooden Fences
	var lantern_coords: Array[Vector2] = [
		Vector2(-4.5, 16.0), Vector2(4.5, 16.0),
		Vector2(-9.5, 34.0), Vector2(9.5, 34.0),
		Vector2(-9.5, 50.0), Vector2(9.5, 50.0),
		Vector2(-4.5, 66.0), Vector2(4.5, 66.0),
		Vector2(27.0, 44.0), Vector2(-27.0, 44.0)
	]
	for i in range(lantern_coords.size()):
		var lc: Vector2 = lantern_coords[i]
		_create_lantern_post(holder, Vector3(lc.x, get_terrain_height(lc.x, lc.y), lc.y), i % 2 == 0)

	# Village perimeter fences along plateau edge gaps
	var fence_arcs: Array[Array] = [
		[Vector2(-24.0, 20.0), Vector2(-18.0, 16.0)],
		[Vector2(18.0, 16.0), Vector2(24.0, 20.0)],
		[Vector2(-28.0, 62.0), Vector2(-20.0, 68.0)],
		[Vector2(20.0, 68.0), Vector2(28.0, 62.0)]
	]
	for arc in fence_arcs:
		_create_fence_line(holder, arc[0], arc[1], 4)

	# Stone gate pillars at North & East & West exits
	_create_stone_gate(holder, Vector3(0.0, get_terrain_height(0.0, 12.0), 12.0), 0.0, 6.2)
	_create_stone_gate(holder, Vector3(29.0, get_terrain_height(29.0, 46.0), 46.0), PI * 0.5, 5.8)
	_create_stone_gate(holder, Vector3(-29.0, get_terrain_height(-29.0, 48.0), 48.0), PI * 0.5, 5.8)

func _build_traditional_building(parent: Node3D, b_id: String, label: String, interact: String, pos: Vector3, size: Vector3, rot_y: float, roof_mat: Material, two_tier: bool, add_light: bool, interact_rad: float) -> void:
	var root := Node3D.new()
	root.name = "Building_" + b_id
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	# Stone foundation plinth
	_add_box_mesh(root, Vector3(0.0, 0.22, 0.0), Vector3(size.x + 1.0, 0.55, size.z + 1.0), _mats["stone"])

	# Main plaster & timber body
	var wall_h: float = size.y * (0.58 if two_tier else 0.92)
	_add_box_mesh(root, Vector3(0.0, 0.45 + wall_h * 0.5, 0.0), Vector3(size.x, wall_h, size.z), _mats["plaster"])

	# Corner wooden/vermilion pillars
	var px: float = size.x * 0.5 + 0.08
	var pz: float = size.z * 0.5 + 0.08
	var pillar_mat: Material = _mats["pillar_red"] if interact != "" else _mats["wood_dark"]
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add_cyl_mesh(root, Vector3(sx * px, 0.45 + wall_h * 0.5, sz * pz), 0.16, 0.18, wall_h + 0.1, pillar_mat)

	# Doorway frame on +Z front
	_add_box_mesh(root, Vector3(0.0, 1.45, size.z * 0.5 + 0.04), Vector3(1.6, 2.0, 0.12), _mats["wood_dark"])
	_add_box_mesh(root, Vector3(-1.1, 2.35, size.z * 0.5 + 0.35), Vector3(0.24, 0.32, 0.24), _mats["lantern_glow"])
	_add_box_mesh(root, Vector3(1.1, 2.35, size.z * 0.5 + 0.35), Vector3(0.24, 0.32, 0.24), _mats["lantern_glow"])

	# Pitched gable roof
	var roof_y: float = 0.45 + wall_h
	_add_pitched_roof(root, Vector3(0.0, roof_y, 0.0), Vector3(size.x + 1.5, 1.85, size.z + 1.4), roof_mat)

	if two_tier:
		var upper_w: float = size.x * 0.72
		var upper_d: float = size.z * 0.72
		var upper_h: float = size.y * 0.46
		var upper_y: float = roof_y + 1.15
		_add_box_mesh(root, Vector3(0.0, upper_y + upper_h * 0.5, 0.0), Vector3(upper_w, upper_h, upper_d), _mats["plaster_warm"])
		_add_pitched_roof(root, Vector3(0.0, upper_y + upper_h, 0.0), Vector3(upper_w + 1.3, 1.65, upper_d + 1.2), roof_mat)

	if add_light:
		_add_omni_light(root, Vector3(0.0, 2.8, size.z * 0.5 + 1.2), Color(1.0, 0.73, 0.36), 14.0, 1.1)

	# Tall 10.0m StaticBody3D collider covering full footprint (ground + aerial blocking)
	var collider_body := StaticBody3D.new()
	collider_body.name = "BuildingCollider_" + b_id
	collider_body.collision_layer = 1
	collider_body.collision_mask = 0
	root.add_child(collider_body)
	_add_box_collider(collider_body, Vector3(0.0, 4.75, 0.0), Vector3(size.x + 0.9, 10.0, size.z + 0.9), Vector3.ZERO)

	if interact != "":
		buildings_meta.append({
			"id": b_id,
			"label": label,
			"interact": interact,
			"pos": pos,
			"radius": interact_rad
		})

func _add_pitched_roof(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var prism := PrismMesh.new()
	prism.size = Vector3(size.z, size.y, size.x)
	var inst := MeshInstance3D.new()
	inst.mesh = prism
	inst.material_override = mat
	inst.position = pos + Vector3(0.0, size.y * 0.5 - 0.05, 0.0)
	inst.rotation.y = PI * 0.5
	parent.add_child(inst)
	# Ridge beam
	_add_box_mesh(parent, pos + Vector3(0.0, size.y - 0.02, 0.0), Vector3(size.x + 0.3, 0.18, 0.22), _mats["wood_dark"])

# ---------------------------------------------------------------------------
# Zone 2: Ngoai Trai (Outpost, Bamboo Valley, River, Boar Boss Clearing)
# ---------------------------------------------------------------------------

func _build_outpost_and_east_zone() -> void:
	var holder := Node3D.new()
	holder.name = "NgoaiTrai"
	add_child(holder)

	# Tien tram Ngoai Trai at (36, 48)
	var watch_pos := Vector3(36.0, get_terrain_height(36.0, 48.0), 48.0)
	_build_outpost_watch(holder, watch_pos)

	# Thiet Bi Tru Vuong Boss Clearing markers at (76, 10)
	var boss_pos := Vector3(76.0, get_terrain_height(76.0, 10.0), 10.0)
	_build_boar_clearing_props(holder, boss_pos)

	# Bamboo groves & mossy boulders across east valley (keeping river, bridges, roads & boss arena clear)
	var grove_centers: Array[Vector2] = [
		Vector2(42.0, 64.0), Vector2(48.0, 34.0), Vector2(39.0, 8.0),
		Vector2(54.0, -4.0), Vector2(82.0, 42.0), Vector2(84.0, -14.0),
		Vector2(72.0, 60.0), Vector2(90.0, 26.0), Vector2(62.0, -30.0)
	]
	for gc in grove_centers:
		for _j in range(6):
			var ox: float = gc.x + _rng.randf_range(-5.5, 5.5)
			var oz: float = gc.y + _rng.randf_range(-5.5, 5.5)
			if _is_prop_spot_clear(ox, oz, 3.0):
				_create_bamboo_clump(holder, Vector3(ox, get_terrain_height(ox, oz), oz))

	# Scattered mossy boulders along riverbanks & valley
	for _i in range(28):
		var bx: float = _rng.randf_range(33.0, 96.0)
		var bz: float = _rng.randf_range(-28.0, 78.0)
		if _is_prop_spot_clear(bx, bz, 3.2):
			_create_boulder(holder, Vector3(bx, get_terrain_height(bx, bz), bz), _rng.randf_range(0.9, 1.9), true)

func _build_outpost_watch(parent: Node3D, pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "Building_watch"
	root.position = pos
	root.rotation.y = 0.65
	parent.add_child(root)

	_add_box_mesh(root, Vector3(0.0, 0.2, 0.0), Vector3(6.0, 0.45, 5.2), _mats["stone_moss"])
	_add_box_mesh(root, Vector3(0.0, 1.65, 0.0), Vector3(5.0, 2.6, 4.2), _mats["wood"])
	_add_pitched_roof(root, Vector3(0.0, 2.95, 0.0), Vector3(6.4, 1.7, 5.4), _mats["roof_thatch"])
	_create_campfire(root, Vector3(0.0, 0.0, 4.2), true)

	var body := StaticBody3D.new()
	body.name = "BuildingCollider_watch"
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_add_box_collider(body, Vector3(0.0, 4.75, 0.0), Vector3(5.8, 10.0, 5.0), Vector3.ZERO)

	buildings_meta.append({
		"id": "watch",
		"label": "Tiền trạm Ngoại Trại",
		"interact": "watch",
		"pos": pos,
		"radius": 3.8
	})

func _build_boar_clearing_props(parent: Node3D, center: Vector3) -> void:
	var root := Node3D.new()
	root.name = "BoarBossClearing"
	root.position = center
	parent.add_child(root)

	# Mud-stone perimeter boulders & broken tusks/totems
	for i in range(8):
		var ang: float = float(i) * TAU / 8.0 + 0.3
		var rx: float = cos(ang) * 11.2
		var rz: float = sin(ang) * 11.2
		var wy: float = get_terrain_height(center.x + rx, center.z + rz) - center.y
		_create_boulder(root, Vector3(rx, wy, rz), 1.35 if i % 2 == 0 else 0.95, true)

# ---------------------------------------------------------------------------
# Zone 3: Cho Duoi Chan Nui (West Market Pass & Dark Pine Woods)
# ---------------------------------------------------------------------------

func _build_market_and_west_zone() -> void:
	var holder := Node3D.new()
	holder.name = "DuoiChanNui"
	add_child(holder)

	# Market stalls with colored awnings along the caravan pass
	var stall_specs: Array[Array] = [
		[Vector3(-40.0, 0.0, 38.0), -1.35, "cloth_red"],
		[Vector3(-41.0, 0.0, 48.0), -1.55, "cloth_ochre"],
		[Vector3(-54.0, 0.0, 35.0), 1.45, "cloth_indigo"],
		[Vector3(-55.0, 0.0, 46.0), 1.60, "cloth_jade"],
		[Vector3(-42.0, 0.0, 58.0), -1.40, "cloth_ochre"],
		[Vector3(-54.0, 0.0, 59.0), 1.45, "cloth_red"]
	]
	for i in range(stall_specs.size()):
		var sp: Array = stall_specs[i]
		var p: Vector3 = sp[0]
		p.y = get_terrain_height(p.x, p.z)
		_create_market_stall(holder, "Stall_%d" % i, p, sp[1], _mats[sp[2]])

	# Caravan campfire & supply crates in market square
	var fire_pos := Vector3(-47.5, get_terrain_height(-47.5, 47.0), 47.0)
	_create_campfire(holder, fire_pos, true)
	_create_crate_cluster(holder, Vector3(-49.5, get_terrain_height(-49.5, 42.0), 42.0))
	_create_crate_cluster(holder, Vector3(-45.5, get_terrain_height(-45.5, 53.0), 53.0))

	# Dark pine woods in north-west around Cuong Lang Vuong ambush (-68, -12)
	for _i in range(44):
		var px: float = _rng.randf_range(-95.0, -34.0)
		var pz: float = _rng.randf_range(-28.0, 20.0)
		if Vector2(px + 68.0, pz + 12.0).length() < 11.5:
			continue
		if _is_prop_spot_clear(px, pz, 3.0):
			_create_pine_tree(holder, Vector3(px, get_terrain_height(px, pz), pz), _rng.randf_range(0.95, 1.45))

	# Mixed broadleaf & boulders in south-west meadow
	for _i in range(22):
		var tx: float = _rng.randf_range(-94.0, -34.0)
		var tz: float = _rng.randf_range(24.0, 86.0)
		if _is_prop_spot_clear(tx, tz, 3.5):
			if _rng.randf() < 0.65:
				_create_broadleaf_tree(holder, Vector3(tx, get_terrain_height(tx, tz), tz), _rng.randf_range(0.9, 1.35))
			else:
				_create_boulder(holder, Vector3(tx, get_terrain_height(tx, tz), tz), _rng.randf_range(1.0, 1.8), false)

func _create_market_stall(parent: Node3D, stall_name: String, pos: Vector3, rot_y: float, awning_mat: Material) -> void:
	var root := Node3D.new()
	root.name = stall_name
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	_add_box_mesh(root, Vector3(0.0, 0.55, 0.4), Vector3(3.6, 1.1, 1.2), _mats["wood"])
	for sx in [-1.65, 1.65]:
		for sz in [-0.9, 0.9]:
			_add_cyl_mesh(root, Vector3(sx, 1.35, sz), 0.09, 0.11, 2.7, _mats["wood_dark"])
	_add_box_mesh(root, Vector3(0.0, 2.65, 0.0), Vector3(4.1, 0.18, 2.5), awning_mat, Vector3(0.18, 0.0, 0.0))
	_add_box_mesh(root, Vector3(1.2, 2.25, 0.95), Vector3(0.22, 0.28, 0.22), _mats["lantern_glow"])

	var body := StaticBody3D.new()
	body.name = stall_name + "_Collider"
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_add_box_collider(body, Vector3(0.0, 5.0, 0.0), Vector3(4.0, 10.0, 2.4), Vector3.ZERO)

func _create_crate_cluster(parent: Node3D, pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	_add_box_mesh(root, Vector3(-0.45, 0.42, 0.0), Vector3(0.85, 0.85, 0.85), _mats["wood"], Vector3(0.0, 0.3, 0.0))
	_add_box_mesh(root, Vector3(0.45, 0.36, 0.35), Vector3(0.72, 0.72, 0.72), _mats["wood_dark"], Vector3(0.0, -0.2, 0.0))
	_add_box_mesh(root, Vector3(-0.05, 1.15, 0.15), Vector3(0.65, 0.65, 0.65), _mats["wood"], Vector3(0.0, 0.55, 0.0))
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_add_box_collider(body, Vector3(0.0, 0.8, 0.15), Vector3(2.0, 1.8, 1.8), Vector3.ZERO)

# ---------------------------------------------------------------------------
# Zone 4: Nui Thanh Mao (Mountain Trail, Bach Thu Vuong Arena, Hang sau Hoa Tuu)
# ---------------------------------------------------------------------------

func _build_mountain_and_summit_zone() -> void:
	var holder := Node3D.new()
	holder.name = "NuiThanhMao"
	add_child(holder)

	# Summit arena ancient stone pillars & glowing braziers at (0, -76)
	var summit_y: float = get_terrain_height(0.0, -76.0)
	var arena := Node3D.new()
	arena.name = "BachThuVuongArena"
	arena.position = Vector3(0.0, summit_y, -76.0)
	holder.add_child(arena)

	for i in range(8):
		var ang: float = float(i) * TAU / 8.0 + PI * 0.125
		# Leave south trail gap and north cave gap open
		if absf(sin(ang)) > 0.85 and absf(cos(ang)) < 0.45:
			continue
		var px: float = cos(ang) * 14.5
		var pz: float = sin(ang) * 14.5
		_create_arena_pillar(arena, Vector3(px, 0.0, pz), i % 2 == 0)

	# Hang sau Hoa Tuu cavern arch at (0, -96)
	var cave_pos := Vector3(0.0, get_terrain_height(0.0, -96.0), -96.0)
	_build_deep_cave_arch(holder, cave_pos)

	# Pine & cedar silhouettes flanking the switchback ascent
	for _i in range(42):
		var mx: float = _rng.randf_range(-92.0, 92.0)
		var mz: float = _rng.randf_range(-92.0, -30.0)
		if Vector2(mx, mz + 76.0).length() < 18.5:
			continue
		if absf(mx - get_mountain_trail_x(mz)) < 6.5:
			continue
		if _is_prop_spot_clear(mx, mz, 3.0):
			if _rng.randf() < 0.72:
				_create_pine_tree(holder, Vector3(mx, get_terrain_height(mx, mz), mz), _rng.randf_range(0.95, 1.5))
			else:
				_create_boulder(holder, Vector3(mx, get_terrain_height(mx, mz), mz), _rng.randf_range(1.1, 2.3), false)

func _create_arena_pillar(parent: Node3D, pos: Vector3, has_omni: bool) -> void:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)

	_add_box_mesh(root, Vector3(0.0, 0.35, 0.0), Vector3(1.8, 0.7, 1.8), _mats["stone_dark"])
	_add_cyl_mesh(root, Vector3(0.0, 2.1, 0.0), 0.55, 0.70, 3.0, _mats["stone"])
	_add_cyl_mesh(root, Vector3(0.0, 3.7, 0.0), 0.85, 0.45, 0.45, _mats["stone_dark"])
	_add_sphere_mesh(root, Vector3(0.0, 4.05, 0.0), 0.42, _mats["fire_glow"])
	if has_omni:
		_add_omni_light(root, Vector3(0.0, 4.6, 0.0), Color(1.0, 0.56, 0.22), 16.0, 1.25)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_add_cyl_collider(body, Vector3(0.0, 2.5, 0.0), 0.9, 5.0)

func _build_deep_cave_arch(parent: Node3D, pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "Building_deep_cave"
	root.position = pos
	parent.add_child(root)

	# Twin monolithic cavern pillars + rugged lintel + glowing jade-amber cave portal
	_add_box_mesh(root, Vector3(-3.6, 3.2, 0.0), Vector3(3.2, 6.8, 4.4), _mats["stone_dark"])
	_add_box_mesh(root, Vector3(3.6, 3.2, 0.0), Vector3(3.2, 6.8, 4.4), _mats["stone_dark"])
	_add_box_mesh(root, Vector3(0.0, 6.4, -0.2), Vector3(10.6, 2.6, 5.0), _mats["stone_dark"])
	_add_box_mesh(root, Vector3(0.0, 3.0, -2.0), Vector3(4.8, 5.6, 1.4), _make_mat(Color(0.04, 0.05, 0.06), 0.98))
	_add_cyl_mesh(root, Vector3(0.0, 0.14, 0.4), 1.9, 2.1, 0.18, _mats["cave_jade"])

	var portal_lbl := Label3D.new()
	portal_lbl.text = "[E] Bước vào Bí Động Hoa Tửu"
	portal_lbl.font_size = 44
	portal_lbl.pixel_size = 0.015
	portal_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	portal_lbl.modulate = Color(0.68, 0.98, 0.84)
	portal_lbl.outline_modulate = Color(0.04, 0.08, 0.07)
	portal_lbl.outline_size = 8
	portal_lbl.position = Vector3(0.0, 4.4, 2.2)
	root.add_child(portal_lbl)

	# Eerie Hoa Tuu jade-amber braziers flanking cave entrance
	for sx in [-2.6, 2.6]:
		_add_cyl_mesh(root, Vector3(sx, 0.85, 2.4), 0.45, 0.55, 1.7, _mats["stone"])
		_add_sphere_mesh(root, Vector3(sx, 1.9, 2.4), 0.35, _mats["cave_jade"])
	_add_omni_light(root, Vector3(0.0, 3.2, 2.6), Color(0.38, 0.92, 0.72), 17.0, 1.3)

	# Keep center doorway open so player can walk into the cave mouth and trigger entry
	var body := StaticBody3D.new()
	body.name = "BuildingCollider_deep_cave"
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_add_box_collider(body, Vector3(-3.6, 4.8, -0.2), Vector3(3.2, 10.0, 4.6), Vector3.ZERO)
	_add_box_collider(body, Vector3(3.6, 4.8, -0.2), Vector3(3.2, 10.0, 4.6), Vector3.ZERO)
	_add_box_collider(body, Vector3(0.0, 4.8, -2.3), Vector3(4.6, 10.0, 1.2), Vector3.ZERO)

	buildings_meta.append({
		"id": "deep_cave",
		"label": "Hang sâu · Hoa Tửu",
		"interact": "deep_cave",
		"pos": pos,
		"radius": 4.6
	})

# ---------------------------------------------------------------------------
# Perimeter Cliffs & Outer Misty Silhouettes (Zero Black Void Corners)
# ---------------------------------------------------------------------------

func _build_perimeter_cliffs_and_forest() -> void:
	var holder := Node3D.new()
	holder.name = "PerimeterSilhouettes"
	add_child(holder)

	# Sculpted cliff monoliths along the outer rim (outside +/- 106)
	for i in range(64):
		var ang: float = float(i) * TAU / 64.0
		var radius_rect: float = 112.0 + _rng.randf_range(0.0, 26.0)
		var cx: float = clampf(cos(ang) * radius_rect * 1.18, -152.0, 152.0)
		var cz: float = clampf(sin(ang) * radius_rect * 1.18, -152.0, 152.0)
		if absf(cx) < 107.0 and absf(cz) < 107.0:
			continue
		var cy: float = get_terrain_height(cx, cz)
		var rock := MeshInstance3D.new()
		var box := BoxMesh.new()
		var sx: float = _rng.randf_range(8.0, 16.0)
		var sy: float = _rng.randf_range(9.0, 20.0)
		var sz: float = _rng.randf_range(8.0, 16.0)
		box.size = Vector3(sx, sy, sz)
		rock.mesh = box
		rock.material_override = _mats["stone_dark"]
		rock.position = Vector3(cx, cy + sy * 0.25, cz)
		rock.rotation = Vector3(_rng.randf_range(-0.12, 0.12), _rng.randf_range(0.0, TAU), _rng.randf_range(-0.12, 0.12))
		holder.add_child(rock)

	# Dense outer pine/bamboo silhouettes in the mist band [108, 152]
	for _i in range(95):
		var side: int = _rng.randi_range(0, 3)
		var tx: float = 0.0
		var tz: float = 0.0
		match side:
			0:
				tx = _rng.randf_range(-148.0, 148.0)
				tz = _rng.randf_range(-148.0, -108.0)
			1:
				tx = _rng.randf_range(-148.0, 148.0)
				tz = _rng.randf_range(108.0, 148.0)
			2:
				tx = _rng.randf_range(108.0, 148.0)
				tz = _rng.randf_range(-112.0, 112.0)
			3:
				tx = _rng.randf_range(-148.0, -108.0)
				tz = _rng.randf_range(-112.0, 112.0)
		var ty: float = get_terrain_height(tx, tz)
		_create_pine_tree(holder, Vector3(tx, ty, tz), _rng.randf_range(1.2, 1.9), false)

# ---------------------------------------------------------------------------
# Exposed Metadata for Main3D & MiniMap
# ---------------------------------------------------------------------------

func _populate_npcs_metadata() -> void:
	npcs_meta.clear()
	var defs: Array[Array] = [
		# Co Nguyet Son Trai
		["elder", "Gia lão học đường", "elder", "awakening", 0.0, 28.0, true],
		["waiter", "Tiểu nhị A Phúc", "waiter", "inn", 10.5, 57.5, true],
		["merchant", "Cổ thương Giang Nha", "merchant", "shop", 12.2, 42.0, true],
		["herbalist", "Dược sư Lâm", "cultivator", "herbalist", -11.5, 57.5, true],
		["guard", "Cổ sư giữ cổng", "guard", "guard", 3.6, 14.5, true],
		["villager_0", "A Vân", "student", "", -4.5, 36.0, false],
		["villager_1", "Cổ Nguyệt Dung", "student", "", 5.2, 46.5, false],
		["villager_2", "Bà bán trà", "merchant", "", -3.8, 67.5, false],
		["villager_3", "Trần thợ mộc", "cultivator", "", 8.0, 31.0, false],
		["villager_4", "Dược đồng", "cultivator", "", -9.5, 44.0, false],
		# Ngoai Trai
		["hunter", "Thợ săn lão Đỗ", "guard", "hunter", 40.5, 45.5, true],
		["scout1", "Tuần sơn Cổ Nguyệt", "guard", "guard", 53.0, 24.5, false],
		# Cho Duoi Chan Nui
		["peddler", "Thương nhân Vương", "merchant", "shop", -44.2, 45.0, true],
		["watchman", "Phu canh dưới núi", "guard", "guard", -49.5, 22.0, true],
		["market_0", "Khách bộ hành", "cultivator", "", -47.0, 54.0, false],
		["market_1", "Tiều phu", "guard", "", -52.0, 36.5, false],
		# Nui Thanh Mao
		["cavekeeper", "Lão nhân hái thuốc", "elder", "cave", -7.5, -42.0, true]
	]
	for d in defs:
		var nx: float = float(d[4])
		var nz: float = float(d[5])
		npcs_meta.append({
			"id": str(d[0]),
			"name": str(d[1]),
			"role": str(d[2]),
			"special": str(d[3]),
			"pos": Vector3(nx, get_walkable_height(nx, nz), nz),
			"stationary": bool(d[6])
		})

func _populate_enemies_metadata() -> void:
	enemy_spawns_meta.clear()
	var boss_boar_pos := Vector3(76.0, get_terrain_height(76.0, 10.0), 10.0)
	var boss_wolf_pos := Vector3(-68.0, get_terrain_height(-68.0, -12.0), -12.0)
	var boss_summit_pos := Vector3(0.0, get_terrain_height(0.0, -76.0), -76.0)

	enemy_spawns_meta.append({
		"id": "boss_thiet_bi_tru_vuong",
		"name": "Thiết Bì Trư Vương",
		"kind": "boar",
		"pos": boss_boar_pos,
		"hp": 145.0,
		"is_boss": true,
		"is_boar_boss": true,
		"mini_boss": false,
		"arena_center": boss_boar_pos,
		"arena_radius": 13.0
	})
	enemy_spawns_meta.append({
		"id": "boss_cuong_lang_vuong",
		"name": "Cuồng Lang Vương",
		"kind": "crazy_wolf",
		"pos": boss_wolf_pos,
		"hp": 165.0,
		"is_boss": true,
		"is_boar_boss": false,
		"mini_boss": true,
		"arena_center": boss_wolf_pos,
		"arena_radius": 14.0
	})
	enemy_spawns_meta.append({
		"id": "boss_bach_thu_vuong",
		"name": "Bách Thú Vương",
		"kind": "boss",
		"pos": boss_summit_pos,
		"hp": 200.0,
		"is_boss": true,
		"is_boar_boss": false,
		"mini_boss": false,
		"arena_center": boss_summit_pos,
		"arena_radius": 17.0
	})

	var mob_defs: Array[Array] = [
		# Ngoai Trai wolves & boars
		["ngoai_wolf_0", "Sói rừng", "wolf", 46.0, 32.0, 20.0, 12.0],
		["ngoai_wolf_1", "Sói rừng", "wolf", 44.0, 4.0, 20.0, 12.0],
		["ngoai_wolf_2", "Sói rừng", "wolf", 82.0, 34.0, 20.0, 12.0],
		["ngoai_wolf_3", "Sói rừng", "wolf", 80.0, -10.0, 20.0, 12.0],
		["ngoai_wolf_4", "Cuồng lang", "crazy_wolf", 66.0, -24.0, 42.0, 14.0],
		["ngoai_boar_0", "Lợn rừng", "boar", 47.0, 62.0, 58.0, 13.0],
		["ngoai_boar_1", "Lợn rừng", "boar", 84.0, 52.0, 58.0, 13.0],
		["ngoai_boar_2", "Lợn rừng", "boar", 60.0, -6.0, 58.0, 13.0],
		# Duoi Chan Nui north pine woods
		["west_wolf_0", "Sói rừng", "wolf", -46.0, 2.0, 20.0, 12.0],
		["west_wolf_1", "Sói rừng", "wolf", -72.0, 10.0, 20.0, 12.0],
		["west_wolf_2", "Cuồng lang", "crazy_wolf", -56.0, -18.0, 42.0, 14.0],
		["west_boar_0", "Lợn rừng", "boar", -78.0, 34.0, 58.0, 13.0],
		# Nui Thanh Mao mountain ascent
		["mtn_wolf_0", "Sói núi", "wolf", 18.0, -38.0, 22.0, 12.0],
		["mtn_wolf_1", "Sói núi", "wolf", -20.0, -48.0, 22.0, 12.0],
		["mtn_wolf_2", "Cuồng lang", "crazy_wolf", 24.0, -60.0, 45.0, 14.0],
		["mtn_boar_0", "Lợn rừng núi", "boar", -26.0, -64.0, 60.0, 13.0]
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
		["res_herb_0", "herb", false, 42.0, 54.0],
		["res_herb_1", "herb", false, 53.0, 38.0],
		["res_herb_2", "herb", true, 78.0, 28.0],
		["res_herb_3", "herb", false, -38.0, 64.0],
		["res_herb_4", "herb", false, -64.0, 26.0],
		["res_herb_5", "herb", true, -14.0, -48.0],
		["res_ore_0", "ore", false, 44.0, -26.0],
		["res_ore_1", "ore", false, -74.0, -24.0],
		["res_ore_2", "ore", true, 24.0, -68.0],
		["res_ore_3", "ore", false, -26.0, -56.0],
		["res_stone_0", "stone", false, 38.0, 14.0],
		["res_stone_1", "stone", false, -60.0, 52.0],
		["res_stone_2", "stone", false, 12.0, -52.0],
		["res_clue_0", "clue", false, 58.0, 24.0],
		["res_clue_1", "clue", false, -58.0, -4.0],
		["res_clue_2", "clue", true, 4.5, -90.0]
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
# Reusable Prop & Geometry Helpers
# ---------------------------------------------------------------------------

func _is_prop_spot_clear(x: float, z: float, clearance: float) -> bool:
	if absf(x) > 99.0 or absf(z) > 99.0:
		return false
	# Keep river channel & banks clear
	if z >= -54.0 and z <= 94.0 and absf(x - get_river_center_x(z)) < 7.8 + clearance * 0.4:
		return false
	# Keep bridges clear
	if absf(z - BRIDGE_Z_SOUTH) < 5.0 and absf(x - get_river_center_x(BRIDGE_Z_SOUTH)) < 12.0:
		return false
	if absf(z - BRIDGE_Z_NORTH) < 5.0 and absf(x - get_river_center_x(BRIDGE_Z_NORTH)) < 12.0:
		return false
	# Keep roads & plazas clear
	if _get_road_weight(x, z) > 0.18:
		return false
	# Keep village plateau core clear of wild trees/rocks
	if Vector2(x, z - 42.0).length() < 33.0:
		return false
	# Keep outpost & boss clearings clear
	if Vector2(x - 36.0, z - 48.0).length() < 7.5:
		return false
	if Vector2(x - 76.0, z - 10.0).length() < 11.5:
		return false
	if Vector2(x + 47.5, z - 47.0).length() < 15.0:
		return false
	if Vector2(x + 68.0, z + 12.0).length() < 11.5:
		return false
	if Vector2(x, z + 76.0).length() < 17.5:
		return false
	if Vector2(x, z + 96.0).length() < 9.5:
		return false
	return true

func _create_bamboo_clump(parent: Node3D, pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)

	for i in range(3):
		var ang: float = float(i) * TAU / 3.0 + _rng.randf_range(-0.3, 0.3)
		var ox: float = cos(ang) * 0.32
		var oz: float = sin(ang) * 0.32
		var bh: float = _rng.randf_range(5.2, 7.6)
		_add_cyl_mesh(root, Vector3(ox, bh * 0.5, oz), 0.10, 0.14, bh, _mats["bamboo_stalk"])
		_add_sphere_mesh(root, Vector3(ox, bh + 0.3, oz), 0.95, _mats["bamboo_leaf"], Vector3(1.15, 0.65, 1.15))

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_add_cyl_collider(body, Vector3(0.0, 2.5, 0.0), 0.55, 5.0)

func _create_pine_tree(parent: Node3D, pos: Vector3, tree_scale: float, with_collider: bool = true) -> void:
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * tree_scale
	parent.add_child(root)

	_add_cyl_mesh(root, Vector3(0.0, 1.6, 0.0), 0.22, 0.34, 3.2, _mats["wood_dark"])
	_add_cone_mesh(root, Vector3(0.0, 3.3, 0.0), 1.9, 2.5, _mats["pine_leaf"])
	_add_cone_mesh(root, Vector3(0.0, 4.7, 0.0), 1.45, 2.2, _mats["pine_leaf"])
	_add_cone_mesh(root, Vector3(0.0, 5.9, 0.0), 0.95, 1.8, _mats["pine_leaf"])

	if with_collider:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		root.add_child(body)
		_add_cyl_collider(body, Vector3(0.0, 2.5, 0.0), 0.48, 5.0)

func _create_broadleaf_tree(parent: Node3D, pos: Vector3, tree_scale: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * tree_scale
	parent.add_child(root)

	_add_cyl_mesh(root, Vector3(0.0, 1.4, 0.0), 0.25, 0.38, 2.8, _mats["wood"])
	_add_sphere_mesh(root, Vector3(0.0, 3.3, 0.0), 1.65, _mats["broad_leaf"], Vector3(1.2, 0.92, 1.2))
	_add_sphere_mesh(root, Vector3(0.75, 2.9, 0.4), 1.15, _mats["broad_leaf"], Vector3(1.1, 0.85, 1.1))
	_add_sphere_mesh(root, Vector3(-0.7, 3.0, -0.35), 1.10, _mats["broad_leaf"], Vector3(1.1, 0.85, 1.1))

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_add_cyl_collider(body, Vector3(0.0, 2.5, 0.0), 0.50, 5.0)

func _create_boulder(parent: Node3D, pos: Vector3, radius: float, mossy: bool) -> void:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)

	var mat: Material = _mats["stone_moss"] if mossy else _mats["stone_dark"]
	_add_sphere_mesh(root, Vector3(0.0, radius * 0.42, 0.0), radius, mat, Vector3(1.25, 0.78, 1.10))

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_add_cyl_collider(body, Vector3(0.0, radius * 0.55, 0.0), radius * 1.05, maxf(2.2, radius * 1.5))

func _create_lantern_post(parent: Node3D, pos: Vector3, add_omni: bool) -> void:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)

	_add_box_mesh(root, Vector3(0.0, 0.2, 0.0), Vector3(0.5, 0.4, 0.5), _mats["stone"])
	_add_cyl_mesh(root, Vector3(0.0, 1.65, 0.0), 0.10, 0.13, 2.9, _mats["wood_dark"])
	_add_box_mesh(root, Vector3(0.28, 2.95, 0.0), Vector3(0.7, 0.12, 0.12), _mats["wood_dark"])
	_add_lantern_head(root, Vector3(0.55, 2.68, 0.0), add_omni)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_add_cyl_collider(body, Vector3(0.0, 1.5, 0.0), 0.28, 3.0)

func _add_lantern_head(parent: Node3D, pos: Vector3, add_omni: bool) -> void:
	_add_box_mesh(parent, pos, Vector3(0.30, 0.38, 0.30), _mats["lantern_glow"])
	_add_cone_mesh(parent, pos + Vector3(0.0, 0.28, 0.0), 0.28, 0.22, _mats["wood_dark"])
	if add_omni:
		_add_omni_light(parent, pos, Color(1.0, 0.72, 0.32), 13.0, 0.95)

func _create_campfire(parent: Node3D, pos: Vector3, add_omni: bool) -> void:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)

	for i in range(6):
		var a: float = float(i) * TAU / 6.0
		_add_sphere_mesh(root, Vector3(cos(a) * 0.55, 0.14, sin(a) * 0.55), 0.20, _mats["stone_dark"])
	_add_cyl_mesh(root, Vector3(0.0, 0.12, 0.0), 0.09, 0.11, 0.95, _mats["wood_dark"], Vector3(1.2, 0.4, 0.0))
	_add_cyl_mesh(root, Vector3(0.0, 0.12, 0.0), 0.09, 0.11, 0.95, _mats["wood_dark"], Vector3(-1.2, -0.5, 0.6))
	_add_cone_mesh(root, Vector3(0.0, 0.42, 0.0), 0.26, 0.65, _mats["fire_glow"])
	if add_omni:
		_add_omni_light(root, Vector3(0.0, 0.85, 0.0), Color(1.0, 0.58, 0.20), 14.0, 1.2)

func _create_fence_line(parent: Node3D, a: Vector2, b: Vector2, panels: int) -> void:
	var dir: Vector2 = b - a
	var length: float = dir.length()
	var rot_y: float = atan2(dir.x, dir.y)
	for i in range(panels + 1):
		var t: float = float(i) / float(panels)
		var p2: Vector2 = a.lerp(b, t)
		var py: float = get_terrain_height(p2.x, p2.y)
		_add_box_mesh(parent, Vector3(p2.x, py + 0.55, p2.y), Vector3(0.18, 1.15, 0.18), _mats["wood_dark"])
	var mid: Vector2 = (a + b) * 0.5
	var mid_y: float = get_terrain_height(mid.x, mid.y)
	_add_box_mesh(parent, Vector3(mid.x, mid_y + 0.72, mid.y), Vector3(0.10, 0.12, length), _mats["wood"], Vector3(0.0, rot_y, 0.0))
	_add_box_mesh(parent, Vector3(mid.x, mid_y + 0.38, mid.y), Vector3(0.10, 0.12, length), _mats["wood"], Vector3(0.0, rot_y, 0.0))

func _create_stone_gate(parent: Node3D, pos: Vector3, rot_y: float, span: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	var half_s: float = span * 0.5
	for sx in [-half_s, half_s]:
		_add_box_mesh(root, Vector3(sx, 1.85, 0.0), Vector3(0.85, 3.7, 0.85), _mats["stone"])
		_add_box_mesh(root, Vector3(sx, 3.85, 0.0), Vector3(1.15, 0.35, 1.15), _mats["roof_jade"])
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		root.add_child(body)
		_add_box_collider(body, Vector3(sx, 2.0, 0.0), Vector3(0.95, 4.2, 0.95), Vector3.ZERO)
	_add_box_mesh(root, Vector3(0.0, 3.55, 0.0), Vector3(span + 1.4, 0.45, 0.65), _mats["wood_dark"])
	_add_box_mesh(root, Vector3(0.0, 4.05, 0.0), Vector3(span + 2.0, 0.42, 1.15), _mats["roof_jade"])

func _add_box_mesh(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> void:
	var m := BoxMesh.new()
	m.size = size
	var inst := MeshInstance3D.new()
	inst.mesh = m
	inst.material_override = mat
	inst.position = pos
	inst.rotation = rot
	parent.add_child(inst)

func _add_cyl_mesh(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, height: float, mat: Material, rot: Vector3 = Vector3.ZERO) -> void:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = height
	m.radial_segments = 10
	var inst := MeshInstance3D.new()
	inst.mesh = m
	inst.material_override = mat
	inst.position = pos
	inst.rotation = rot
	parent.add_child(inst)

func _add_cone_mesh(parent: Node3D, pos: Vector3, bot_r: float, height: float, mat: Material) -> void:
	_add_cyl_mesh(parent, pos, 0.02, bot_r, height, mat)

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

func _build_mist_drifts() -> void:
	var holder := Node3D.new()
	holder.name = "CoPhongMistDrifts"
	add_child(holder)
	var mist_mat := StandardMaterial3D.new()
	mist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mist_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mist_mat.albedo_color = Color(0.88, 0.90, 0.84, 0.11)
	var spots: Array[Vector3] = [
		Vector3(54.0, 0.9, 44.0),
		Vector3(58.0, 1.0, 6.0),
		Vector3(50.0, 1.1, -32.0),
		Vector3(-12.0, 4.6, -54.0),
		Vector3(10.0, 5.4, -78.0),
		Vector3(0.0, 6.0, -93.0),
		Vector3(-56.0, 1.5, -14.0),
		Vector3(-42.0, 1.4, 52.0),
	]
	for idx in range(spots.size()):
		var inst := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(22.0 + float(idx % 3) * 6.0, 14.0 + float(idx % 2) * 5.0)
		inst.mesh = plane
		inst.material_override = mist_mat
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.position = spots[idx]
		inst.rotation.y = float(idx) * 0.45
		holder.add_child(inst)
		_mist_nodes.append(inst)
