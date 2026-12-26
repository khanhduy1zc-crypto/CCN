extends Node3D
class_name OpenWorld3D

const Garden = preload("res://world3d/garden_3d.gd")
const SceneryBatch = preload("res://world3d/scenery_batch_3d.gd")
const SceneryCollision := preload("res://world3d/scenery_collision_3d.gd")
const ClanHouse = preload("res://world3d/clan_house_3d.gd")
const TerrainGrid = preload("res://world3d/terrain_grid_3d.gd")
const WuxiaStyleScript: GDScript = preload("res://world3d/wuxia_style_3d.gd")
const VillageLife = preload("res://world3d/village_life_3d.gd")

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

var _terrain_grid: TerrainGrid
var buildings_meta: Array[Dictionary] = []
var npcs_meta: Array[Dictionary] = []
var enemy_spawns_meta: Array[Dictionary] = []
var resources_meta: Array[Dictionary] = []
var map_id: String = "co_nguyet_trai"
var map_data: Dictionary = {"name": "Cổ Nguyệt Sơn Trại · Thanh Mao Sơn"}

var _water_material: Material = null
var _water_time: float = 0.0
var _mist_nodes: Array[Node3D] = []
var _mats: Dictionary = {}
var _view_target := Vector3.INF
var _model_cache: Dictionary = {}
var _pine_mesh: ArrayMesh
var _broadleaf_mesh: ArrayMesh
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
	_build_wuxia_ground_dressing()
	_build_mist_drifts()
	_populate_npcs_metadata()
	_populate_enemies_metadata()
	_populate_resources_metadata()

func set_view_target(feet: Vector3) -> void:
	if _view_target == feet:
		return
	_view_target = feet
	WuxiaStyleScript.set_view_target(_mats, feet)

func _process(delta: float) -> void:
	_water_time += delta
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
	if _terrain_grid != null:
		return _terrain_grid.sample_color(x, z)
	var h: float = get_terrain_height(x, z)
	var eps: float = 1.0
	var hx: float = get_terrain_height(x + eps, z) - get_terrain_height(x - eps, z)
	var hz: float = get_terrain_height(x, z + eps) - get_terrain_height(x, z - eps)
	var normal: Vector3 = Vector3(-hx, 2.0 * eps, -hz).normalized()
	return _biome_color(x, z, h, normal.y, _get_road_weight(x, z))

func _biome_color(x: float, z: float, h: float, up: float, road_w: float) -> Color:
	var zone_id: String = str(get_zone_at(Vector3(x, h, z)).get("id", "co_nguyet_trai"))
	var grass_col: Color = Color(0.27, 0.45, 0.24)
	var road_col: Color = Color(0.55, 0.52, 0.46)

	match zone_id:
		"co_nguyet_trai":
			grass_col = Color(0.255, 0.435, 0.25)
			road_col = Color(0.50, 0.46, 0.39)
		"ngoai_trai":
			grass_col = Color(0.215, 0.41, 0.245)
			road_col = Color(0.46, 0.40, 0.30)
		"duoi_chan_nui":
			var north_pine_t: float = _smooth_step(12.0, -8.0, z)
			grass_col = Color(0.32, 0.38, 0.18).lerp(Color(0.13, 0.23, 0.15), north_pine_t)
			road_col = Color(0.48, 0.39, 0.27)
		"nui_thanh_mao":
			var high_t: float = _smooth_step(1.6, 5.2, h)
			grass_col = Color(0.21, 0.36, 0.21).lerp(Color(0.32, 0.35, 0.30), high_t)
			road_col = Color(0.44, 0.42, 0.40)

	var col: Color = grass_col

	# Subtle mottled ground variation
	var patch: float = 0.5 + 0.5 * sin(x * 0.17) * cos(z * 0.19)
	col = col.lerp(col.darkened(0.14), patch * 0.35)

	# Roads & stone plazas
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
	var slope_rock: float = _smooth_step(0.86, 0.62, up)
	col = col.lerp(Color(0.35, 0.36, 0.38), slope_rock)

	# High misty ridge granite
	if h > 7.5:
		col = col.lerp(Color(0.41, 0.43, 0.45), _smooth_step(7.5, 16.0, h) * 0.65)

	return col

# ---------------------------------------------------------------------------
# Materials, Environment & Lighting
# ---------------------------------------------------------------------------

func _make_mat(albedo: Color, rough: float = 0.85, _metal: float = 0.0, emit: Color = Color.BLACK, emit_energy: float = 0.0, style_kind: String = "stone") -> Material:
	return WuxiaStyleScript.make_wuxia_prop_material(albedo, style_kind, rough, emit, emit_energy)

func _init_materials() -> void:
	_mats["plaster"] = _make_mat(Color(0.93, 0.88, 0.76), 0.88, 0.0, Color.BLACK, 0.0, "plaster")
	_mats["plaster_warm"] = _make_mat(Color(0.87, 0.78, 0.63), 0.88, 0.0, Color.BLACK, 0.0, "plaster")
	_mats["wood"] = _make_mat(Color(0.40, 0.23, 0.13), 0.78, 0.0, Color.BLACK, 0.0, "wood")
	_mats["wood_dark"] = _make_mat(Color(0.21, 0.12, 0.08), 0.82, 0.0, Color.BLACK, 0.0, "wood")
	_mats["pillar_red"] = _make_mat(Color(0.68, 0.16, 0.13), 0.58, 0.0, Color.BLACK, 0.0, "wood")
	_mats["roof_jade"] = _make_mat(Color(0.14, 0.35, 0.32), 0.52, 0.10, Color.BLACK, 0.0, "roof_tile")
	_mats["roof_slate"] = _make_mat(Color(0.21, 0.26, 0.31), 0.56, 0.08, Color.BLACK, 0.0, "roof_tile")
	_mats["roof_crimson"] = _make_mat(Color(0.58, 0.17, 0.14), 0.52, 0.10, Color.BLACK, 0.0, "roof_tile")
	_mats["roof_thatch"] = _make_mat(Color(0.66, 0.52, 0.26), 0.90, 0.0, Color.BLACK, 0.0, "thatch")
	_mats["stone"] = _make_mat(Color(0.55, 0.53, 0.47), 0.84, 0.0, Color.BLACK, 0.0, "stone")
	_mats["ceramic"] = _make_mat(Color(0.56, 0.34, 0.16), 0.36, 0.08, Color.BLACK, 0.0, "stone")
	_mats["stone_dark"] = _make_mat(Color(0.31, 0.33, 0.36), 0.88, 0.0, Color.BLACK, 0.0, "stone")
	_mats["stone_moss"] = _make_mat(Color(0.25, 0.34, 0.22), 0.88, 0.0, Color.BLACK, 0.0, "stone")
	_mats["bamboo_stalk"] = _make_mat(Color(0.24, 0.50, 0.21), 0.78, 0.0, Color.BLACK, 0.0, "foliage")
	_mats["bamboo_node"] = _make_mat(Color(0.38, 0.54, 0.25), 0.78, 0.0, Color.BLACK, 0.0, "wood")
	_mats["bamboo_leaf"] = _make_mat(Color(0.18, 0.44, 0.18), 0.84, 0.0, Color.BLACK, 0.0, "foliage")
	_mats["bamboo_leaf_dark"] = _make_mat(Color(0.11, 0.30, 0.14), 0.86, 0.0, Color.BLACK, 0.0, "foliage")
	_mats["pine_leaf"] = _make_mat(Color(0.10, 0.25, 0.16), 0.86, 0.0, Color.BLACK, 0.0, "foliage")
	_mats["broad_leaf"] = _make_mat(Color(0.16, 0.42, 0.18), 0.84, 0.0, Color.BLACK, 0.0, "foliage")
	_mats["broad_leaf_dark"] = _make_mat(Color(0.09, 0.26, 0.12), 0.88, 0.0, Color.BLACK, 0.0, "foliage")
	_mats["broad_leaf_bright"] = _make_mat(Color(0.24, 0.50, 0.21), 0.82, 0.0, Color.BLACK, 0.0, "foliage")
	_mats["grass_tuft"] = _make_mat(Color(0.22, 0.46, 0.19), 0.84, 0.0, Color.BLACK, 0.0, "foliage")
	_mats["flower_gold"] = _make_mat(Color(0.95, 0.78, 0.22), 0.78, 0.0, Color(0.65, 0.48, 0.10), 0.12, "foliage")
	_mats["flower_plum"] = _make_mat(Color(0.90, 0.34, 0.44), 0.78, 0.0, Color(0.58, 0.18, 0.24), 0.10, "foliage")
	_mats["lantern_glow"] = _make_mat(Color(0.92, 0.25, 0.09), 0.30, 0.0, Color(1.0, 0.35, 0.08), 0.70, "emissive")
	_mats["window_warm"] = _make_mat(Color(0.74, 0.5, 0.245), 0.42, 0.0, Color(0.98, 0.65, 0.26), 0.17, "emissive")
	_mats["fire_glow"] = _make_mat(Color(1.0, 0.54, 0.16), 0.35, 0.0, Color(1.0, 0.40, 0.08), 2.1, "emissive")
	_mats["pool_jade"] = _make_mat(Color(0.10, 0.50, 0.46), 0.45, 0.0, Color(0.05, 0.47, 0.39), 0.24, "crystal")
	_mats["cave_jade"] = _make_mat(Color(0.20, 0.82, 0.62), 0.26, 0.0, Color(0.12, 0.52, 0.41), 0.64, "crystal")
	_mats["cloth_red"] = _make_mat(Color(0.74, 0.18, 0.14), 0.84, 0.0, Color.BLACK, 0.0, "plaster")
	_mats["cloth_ochre"] = _make_mat(Color(0.84, 0.58, 0.18), 0.84, 0.0, Color.BLACK, 0.0, "plaster")
	_mats["cloth_indigo"] = _make_mat(Color(0.18, 0.32, 0.54), 0.84, 0.0, Color.BLACK, 0.0, "plaster")
	_mats["cloth_jade"] = _make_mat(Color(0.18, 0.52, 0.40), 0.84, 0.0, Color.BLACK, 0.0, "plaster")
	_mats["gold_trim"] = _make_mat(Color(0.82, 0.59, 0.19), 0.36, 0.0, Color(0.42, 0.27, 0.05), 0.08, "crystal")
	_mats["bronze_lacquer"] = _make_mat(Color(0.44, 0.31, 0.14), 0.62, 0.0, Color.BLACK, 0.0, "wood")

func _build_environment_and_lighting() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.25, 0.45, 0.58)
	sky_mat.sky_horizon_color = Color(0.90, 0.85, 0.72)
	sky_mat.ground_bottom_color = Color(0.18, 0.25, 0.20)
	sky_mat.ground_horizon_color = Color(0.72, 0.71, 0.58)
	sky_mat.sun_angle_max = 24.0

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.74
	env.ambient_light_color = Color(0.66, 0.78, 0.90)
	env.ambient_light_energy = 0.36
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.76, 0.80, 0.74)
	env.fog_light_energy = 0.74
	env.fog_density = 0.0028
	env.fog_sky_affect = 0.40
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.18
	env.glow_bloom = 0.015
	env.glow_hdr_threshold = 1.15

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_color = Color(1.0, 0.90, 0.72)
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	# At the furthest camera zoom, visible ground ends around 50 metres.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.43
	sun.directional_shadow_max_distance = 56.0
	sun.shadow_bias = 0.024
	sun.shadow_normal_bias = 0.72
	sun.rotation = Vector3(-0.87, -0.82, 0.0)
	add_child(sun)

# ---------------------------------------------------------------------------
# Terrain ArrayMesh + Collision + Water Ribbon
# ---------------------------------------------------------------------------

func _build_terrain_mesh() -> void:
	_terrain_grid = TerrainGrid.new()
	var mesh := _terrain_grid.build(MESH_HALF, GRID_STEP, get_terrain_height, _get_road_weight, _biome_color)
	var terrain_mat: Material = WuxiaStyleScript.make_open_world_terrain_material()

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

	_water_material = WuxiaStyleScript.make_river_water_material()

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
	var deck := SceneryBatch.new()
	var segs: int = 11
	var total_len: float = BRIDGE_HALF_LEN_X * 2.0
	var seg_len: float = total_len / float(segs)
	for i in range(segs):
		var t: float = (float(i) + 0.5) / float(segs)
		var lx: float = -BRIDGE_HALF_LEN_X + t * total_len
		var ly: float = sin(t * PI) * 0.85
		var slope_angle: float = atan2(cos(t * PI) * PI * 0.85 / total_len, 1.0)
		var is_edge: bool = i == 0 or i == segs - 1
		var rotation_z := Vector3(0.0, 0.0, slope_angle)
		deck.box(Vector3(lx, ly - 0.14, 0.0), Vector3(seg_len + 0.12, 0.28, 4.5), _mats.stone if is_edge else _mats.wood, rotation_z)
		if not is_edge:
			# Cross planks and a pair of pegged sleepers following the arch.
			for offset: float in [-0.5, 0.5]:
				var seam := Vector3(lx + offset * seg_len * 0.5, ly + 0.013 + tan(slope_angle) * offset * seg_len * 0.5, 0)
				deck.box(seam, Vector3(0.026, 0.018, 4.47), _mats.wood_dark, rotation_z)
				var sleeper := Vector3(lx, ly + 0.016, offset * 3.6)
				deck.box(sleeper, Vector3(seg_len + 0.04, 0.06, 0.18), _mats.wood_dark, rotation_z)
				deck.cylinder(sleeper + Vector3.UP * 0.035, 0.047, 0.055, 0.022, _mats.gold_trim, rotation_z, 6)
	deck.commit(root)
	_build_lotus_bank(parent, bz)

	# Bridge piers down into riverbed & curved stone arch fascia
	for px in [-4.2, 4.2]:
		_add_box_mesh(root, Vector3(px, -1.1, 0.0), Vector3(1.15, 2.8, 4.8), _mats["stone_dark"])
		_add_box_mesh(root, Vector3(px, 0.05, 0.0), Vector3(1.35, 0.24, 5.0), _mats["stone"])

	# Side railings, carved balusters & glowing lanterns at ends
	for side_z in [-2.12, 2.12]:
		for i in range(8):
			var t_p: float = float(i) / 7.0
			var lx: float = -BRIDGE_HALF_LEN_X + 0.7 + t_p * (total_len - 1.4)
			var ly: float = sin(t_p * PI) * 0.85
			var is_end: bool = i == 0 or i == 7
			_add_box_mesh(root, Vector3(lx, ly + 0.45, side_z), Vector3(0.26 if is_end else 0.16, 1.05 if is_end else 0.85, 0.26 if is_end else 0.16), _mats["stone"] if is_end else _mats["wood_dark"])
			if is_end:
				_add_box_mesh(root, Vector3(lx, ly + 1.02, side_z), Vector3(0.36, 0.14, 0.36), _mats["gold_trim"])
				_add_lantern_head(root, Vector3(lx, ly + 1.28, side_z), i == 0 and side_z > 0.0)
			if i < 7:
				var t_next: float = float(i + 1) / 7.0
				var nx: float = -BRIDGE_HALF_LEN_X + 0.7 + t_next * (total_len - 1.4)
				var ny: float = sin(t_next * PI) * 0.85
				var mid_x: float = (lx + nx) * 0.5
				var mid_y: float = (ly + ny) * 0.5
				var r_ang: float = atan2(ny - ly, nx - lx)
				var r_len: float = Vector2(nx - lx, ny - ly).length()
				_add_box_mesh(root, Vector3(mid_x, mid_y + 0.84, side_z), Vector3(r_len + 0.08, 0.12, 0.16), _mats["pillar_red"], Vector3(0.0, 0.0, r_ang))
				_add_box_mesh(root, Vector3(mid_x, mid_y + 0.42, side_z), Vector3(r_len + 0.04, 0.08, 0.12), _mats["wood"], Vector3(0.0, 0.0, r_ang))

	# Solid walkable StaticBody3D ramp/deck segments (west ramp, center flat, east ramp)
	var body := StaticBody3D.new()
	body.name = "BridgeDeckCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)

	_add_box_collider(body, Vector3(-5.5, 0.26, 0.0), Vector3(6.6, 0.36, 4.6), Vector3(0.0, 0.0, 0.135))
	_add_box_collider(body, Vector3(0.0, 0.68, 0.0), Vector3(5.6, 0.36, 4.6), Vector3.ZERO)
	_add_box_collider(body, Vector3(5.5, 0.26, 0.0), Vector3(6.6, 0.36, 4.6), Vector3(0.0, 0.0, -0.135))
	for side_z in [-2.12, 2.12]:
		_add_box_collider(body, Vector3(0, 0.85, side_z), Vector3(total_len - 1.2, 1.65, 0.19), Vector3.ZERO)

func _build_lotus_bank(holder: Node3D, bz: float) -> void:
	var garden := Garden.new(410 + int(bz))
	for side: float in [-1.0, 1.0]:
		for direction: float in [-1.0, 1.0]:
			var z := bz + direction * (5.65 if side == direction else 6.3)
			garden.lotus(Vector3(get_river_center_x(z) + side * 2.85, WATER_LEVEL + 0.02, z))
			for i in 24:
				var rz := bz + direction * (3.35 + i * 0.39)
				var rx := get_river_center_x(rz) + side * (5.68 + 0.49 * sin(i * 1.97))
				var ry := get_terrain_height(rx, rz)
				if ry > WATER_LEVEL - 0.12 and Vector2(rx - 76.0, rz - 10.0).length() > 7.0:
					garden.tussock(Vector3(rx, ry - 0.15, rz), 0.62 + 0.26 * cos(i * 0.73), true)
	garden.commit(holder, "LotusBankSouth" if bz > 0 else "LotusBankNorth")

# ---------------------------------------------------------------------------
# Zone 1: Co Nguyet Son Trai (Village Plateau)
# ---------------------------------------------------------------------------

func _build_village_zone() -> void:
	var holder := Node3D.new()
	holder.name = "CoNguyetSonTrai"
	add_child(holder)

	_build_plaza_monument(holder)
	_build_plaza_flowers(holder)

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
		Vector2(-8.2, 50.0), Vector2(8.2, 50.0),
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
	_build_herb_garden_and_signposts(holder)
	var village_life := VillageLife.new()
	village_life.name = "VillageLife"
	holder.add_child(village_life)
	village_life.build(self, _mats)

func _build_plaza_monument(holder: Node3D) -> void:
	var mono := Node3D.new()
	mono.name = "ClanPlazaMonument"
	mono.position = Vector3(0.0, get_terrain_height(0.0, 42.0), 42.0)
	holder.add_child(mono)
	# Keep the posts clear of the students on the northern and southern paths.
	for i in range(4):
		var angle := i * PI * 0.5 + PI * 0.25
		var foot := Vector3(cos(angle) * 9.6, 0.18, sin(angle) * 6.6)
		_spawn_packed_model(mono, "res://assets/models3d/ruins/MR_Column_Whole.gltf", foot, angle, Vector3(0.43, 0.40, 0.43), Color(0.66, 0.72, 0.68))

	var batch := SceneryBatch.new()
	# A shallow outer step, raised rim and jade pool around the carved pedestal.
	batch.cylinder(Vector3(0, 0.055, 0), 3.45, 3.68, 0.11, _mats.stone, Vector3.ZERO, 24)
	batch.cylinder(Vector3(0, 0.24, 0), 2.55, 2.75, 0.34, _mats.stone_dark, Vector3.ZERO, 24)
	batch.cylinder(Vector3(0, 0.43, 0), 2.60, 2.58, 0.11, _mats.stone, Vector3.ZERO, 24)
	batch.cylinder(Vector3(0, 0.49, 0), 2.32, 2.32, 0.03, _mats.pool_jade, Vector3.ZERO, 24)
	_spawn_packed_model(mono, "res://assets/models3d/ruins/MR_Temple_Dais.gltf", Vector3(0, 0.54, 0), 0.0, Vector3(0.44, 0.32, 0.44), Color(0.68, 0.74, 0.68))
	batch.cylinder(Vector3(0, 1.45, 0), 0.38, 0.55, 1.05, _mats.stone)
	batch.cylinder(Vector3(0, 2.02, 0), 0.6, 0.43, 0.18, _mats.bronze_lacquer)

	# Two staggered whorls of folded petals meet at the spirit pearl.
	for i in range(16):
		var inner := i % 2 == 1
		var angle := i * TAU / 16.0
		var dir := Vector3(cos(angle), 0, sin(angle))
		var base := Vector3.UP * 2.06 + dir * 0.16
		var tip := Vector3.UP * (2.91 if inner else 2.56) + dir * (0.76 if inner else 1.30)
		var mid := base.lerp(tip, 0.55) - Vector3.UP * 0.14
		var side := dir.cross(Vector3.UP) * (0.26 if inner else 0.33)
		var fold := mid + Vector3.UP * 0.15
		var petal: Material = _mats.gold_trim if inner else _mats.pool_jade
		batch.triangle(base, mid - side, fold, petal)
		batch.triangle(base, fold, mid + side, petal)
		batch.triangle(fold, mid - side, tip, petal)
		batch.triangle(fold, tip, mid + side, petal)
	batch.commit(mono)
	_add_sphere_mesh(mono, Vector3(0, 2.72, 0), 0.39, _mats.cave_jade)
	_add_omni_light(mono, Vector3(0, 3.3, 0), Color(0.55, 0.90, 0.78), 7.0, 0.38)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	mono.add_child(body)
	_add_cyl_collider(body, Vector3(0.0, 1.5, 0.0), 2.2, 3.4)

func _build_plaza_flowers(holder: Node3D) -> void:
	var batch := SceneryBatch.new()
	for i in range(4):
		var angle := i * PI * 0.5 + PI * 0.25
		var pot := Vector3(cos(angle) * 5.2, 1.4, 42.0 + sin(angle) * 5.2)
		batch.cylinder(pot + Vector3.UP * 0.15, 0.68, 0.58, 0.30, _mats.stone_dark)
		batch.cylinder(pot + Vector3.UP * 0.29, 0.72, 0.70, 0.06, _mats.stone)
		batch.cylinder(pot + Vector3.UP * 0.32, 0.60, 0.60, 0.03, _mats.wood_dark)
		_flower_clump(batch, pot + Vector3.UP * 0.34, i)
	# Irregular banks of flowers frame the academy and trace the plaza's edge.
	var garden := Garden.new(221)
	for side: float in [-1.0, 1.0]:
		for i in 26:
			var t := i / 25.0
			var x := side * (3.6 + t * 5.5)
			var z := 30.05 + t * t * 3.8 + 0.24 * sin(i * 0.7)
			for row in 3:
				var p := Vector3(x + 0.11 * cos(i * 1.81), 1.38, z - row * 0.38 + 0.16 * sin(i * 2.83 + row))
				var height := 0.25 + 0.09 * row + 0.07 * sin(i * 2.36)
				garden.tussock(p, height, false)
				if (i + row) % 3 == 0:
					garden.bloom(p + Vector3.UP * height * 0.86, 0.15 + 0.035 * row, i % 7 < 5)
	garden.commit(holder, "AcademyBorders")
	batch.commit(holder)

func _flower_clump(batch: SceneryBatch, center: Vector3, variation: int) -> void:
	var petals: Material = _mats.flower_gold if variation % 3 == 0 else _mats.flower_plum
	for i in range(9):
		var angle := i * TAU / 9.0 + variation
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var width := dir.cross(Vector3.UP) * 0.16
		var tip := center + dir * (0.5 + 0.08 * sin(i)) + Vector3.UP * (0.19 + 0.16 * cos(i + variation))
		var mid := center + dir * 0.23 + Vector3.UP * 0.26
		var leaf: Material = _mats.broad_leaf if i % 2 == 0 else _mats.broad_leaf_bright
		batch.triangle(center, mid - width, tip, leaf)
		batch.triangle(center, tip, mid + width, leaf)
		if i % 3 == 0:
			var flower := mid + Vector3.UP * (0.09 + 0.075 * cos(angle))
			batch.cylinder(flower, 0.051, 0.06, 0.1, _mats.gold_trim, Vector3.ZERO, 5)
			for p in range(5):
				var a := p * TAU / 5.0
				var offset := Vector3(cos(a), 0.0, sin(a)) * 0.088
				batch.cylinder(flower + offset, 0.074, 0.04, 0.076, petals, Vector3.ZERO, 5)

func _build_traditional_building(parent: Node3D, b_id: String, label: String, interact: String, pos: Vector3, size: Vector3, rot_y: float, roof_mat: Material, two_tier: bool, add_light: bool, interact_rad: float) -> void:
	var root := Node3D.new()
	root.name = "Building_" + b_id
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	# Tiered stone foundation plinth + carved entry steps
	_add_box_mesh(root, Vector3(0.0, 0.16, 0.0), Vector3(size.x + 1.25, 0.34, size.z + 1.25), _mats["stone_dark"])
	_add_box_mesh(root, Vector3(0.0, 0.38, 0.0), Vector3(size.x + 0.85, 0.28, size.z + 0.85), _mats["stone"])
	_add_box_mesh(root, Vector3(0.0, 0.16, size.z * 0.5 + 0.72), Vector3(2.2, 0.24, 0.58), _mats["stone"])

	# Fit the timbers, shutters and curved eaves to the actual footprint.
	ClanHouse.build(root, size, _mats, roof_mat, two_tier, interact != "")

	if add_light:
		_add_omni_light(root, Vector3(0.0, 2.8, size.z * 0.5 + 1.2), Color(1.0, 0.70, 0.35), 6.0, 0.38)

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
	_build_river_pier_and_waterfall(holder)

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

	_add_box_mesh(root, Vector3(0.0, 0.23, 0.0), Vector3(6.2, 0.56, 5.4), _mats.stone_moss)
	ClanHouse.build(root, Vector3(5.3, 5.0, 4.6), _mats, _mats.roof_slate, true, true)
	_add_cyl_mesh(root, Vector3(-3.6, 2.6, 2.2), 0.07, 0.09, 5.2, _mats.wood_dark)
	_add_box_mesh(root, Vector3(-4.17, 4.4, 2.2), Vector3(1.1, 1.4, 0.06), _mats.cloth_red)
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
		var wx: float = center.x + rx
		var wz: float = center.z + rz
		if is_on_bridge(wx, wz) or absf(wz - BRIDGE_Z_SOUTH) < 4.2 or absf(wx - get_river_center_x(wz)) < 7.5:
			continue
		var wy: float = get_terrain_height(wx, wz) - center.y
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

	# Caravan campfire, merchant wagon & supply crates in market square
	var fire_pos := Vector3(-47.5, get_terrain_height(-47.5, 47.0), 47.0)
	_create_campfire(holder, fire_pos, true)
	_spawn_packed_model(holder, "res://assets/models3d/village/Prop_Wagon.gltf", Vector3(-47.2, get_terrain_height(-47.2, 51.5), 51.5), 0.45, Vector3(1.05, 1.05, 1.05), Color(0.82, 0.76, 0.68))
	_create_crate_cluster(holder, Vector3(-49.5, get_terrain_height(-49.5, 42.0), 42.0))
	_create_crate_cluster(holder, Vector3(-45.5, get_terrain_height(-45.5, 53.0), 53.0))

	# Dark pine woods in north-west around Cuong Lang Vuong ambush (-68, -12)
	_build_northwest_ruined_shrine(holder, Vector3(-68.0, get_terrain_height(-68.0, -23.0), -23.0))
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

func _build_northwest_ruined_shrine(parent: Node3D, pos: Vector3) -> void:
	var shrine := Node3D.new()
	shrine.name = "NorthwestRuinedShrine"
	shrine.position = pos
	parent.add_child(shrine)
	_spawn_packed_model(shrine, "res://assets/models3d/ruins/MR_Wall_Short.gltf", Vector3(-3.2, 0.65, 0.0), 0.12, Vector3(0.55, 0.55, 0.55), Color(0.68, 0.72, 0.68))
	_spawn_packed_model(shrine, "res://assets/models3d/ruins/MR_Wall_Short.gltf", Vector3(3.2, 0.65, 0.0), -0.12, Vector3(0.55, 0.55, 0.55), Color(0.68, 0.72, 0.68))
	_spawn_packed_model(shrine, "res://assets/models3d/ruins/MR_Column_Broken_Mid.gltf", Vector3(-1.8, 0.65, 1.4), 0.35, Vector3(0.48, 0.52, 0.48), Color(0.72, 0.76, 0.72))
	_spawn_packed_model(shrine, "res://assets/models3d/ruins/MR_Column_Broken_Mid.gltf", Vector3(1.8, 0.65, 1.4), -0.35, Vector3(0.48, 0.52, 0.48), Color(0.72, 0.76, 0.72))
	_spawn_packed_model(shrine, "res://assets/models3d/village/Prop_Vine1.gltf", Vector3(-2.6, 1.4, 0.5), 0.2, Vector3(0.85, 0.85, 0.85), Color(0.55, 0.68, 0.52))
	_spawn_packed_model(shrine, "res://assets/models3d/village/Prop_Vine1.gltf", Vector3(2.6, 1.3, 0.5), -0.3, Vector3(0.85, 0.85, 0.85), Color(0.55, 0.68, 0.52))

func _create_market_stall(parent: Node3D, stall_name: String, pos: Vector3, rot_y: float, awning_mat: Material) -> void:
	var root := Node3D.new()
	root.name = stall_name
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	# Timber counter & framing wooden fences
	_add_box_mesh(root, Vector3(0.0, 0.55, 0.4), Vector3(3.6, 1.1, 1.15), _mats["wood"])
	_add_box_mesh(root, Vector3(0.0, 1.12, 0.4), Vector3(3.75, 0.08, 1.28), _mats["wood_dark"])
	_spawn_packed_model(root, "res://assets/models3d/village/Prop_WoodenFence_Single.gltf", Vector3(-1.95, 0.0, 0.1), PI * 0.5, Vector3(0.75, 0.85, 0.75), Color(0.78, 0.72, 0.64))
	_spawn_packed_model(root, "res://assets/models3d/village/Prop_WoodenFence_Single.gltf", Vector3(1.95, 0.0, 0.1), -PI * 0.5, Vector3(0.75, 0.85, 0.75), Color(0.78, 0.72, 0.64))
	# Crates, ceramic wine/herb jars & woven baskets
	_spawn_packed_model(root, "res://assets/models3d/village/Prop_Crate.gltf", Vector3(-1.35, 0.0, 1.25), 0.22, Vector3(0.68, 0.68, 0.68), Color(0.80, 0.75, 0.66))
	_add_cyl_mesh(root, Vector3(-0.85, 1.32, 0.42), 0.16, 0.22, 0.36, _mats["ceramic"])
	_add_sphere_mesh(root, Vector3(-0.85, 1.48, 0.42), 0.14, _mats["ceramic"])
	_add_cyl_mesh(root, Vector3(-0.40, 1.28, 0.48), 0.14, 0.18, 0.28, _mats["ceramic"])
	_add_cyl_mesh(root, Vector3(0.65, 1.26, 0.42), 0.28, 0.20, 0.22, _mats["plaster_warm"])
	_add_sphere_mesh(root, Vector3(0.65, 1.38, 0.42), 0.20, _mats["bamboo_leaf"])
	_add_cyl_mesh(root, Vector3(1.22, 1.24, 0.45), 0.24, 0.18, 0.18, _mats["wood_dark"])
	_add_sphere_mesh(root, Vector3(1.22, 1.34, 0.45), 0.17, _mats["flower_gold"])
	# Support posts, sloped canopy & draped awning eaves
	for sx in [-1.65, 1.65]:
		for sz in [-0.9, 0.9]:
			_add_cyl_mesh(root, Vector3(sx, 1.38, sz), 0.08, 0.10, 2.75, _mats["wood_dark"])
	_add_box_mesh(root, Vector3(0.0, 2.72, 0.05), Vector3(4.15, 0.14, 2.65), awning_mat, Vector3(0.20, 0.0, 0.0))
	_add_box_mesh(root, Vector3(0.0, 2.42, 1.34), Vector3(4.18, 0.34, 0.06), awning_mat, Vector3(-0.08, 0.0, 0.0))
	_add_box_mesh(root, Vector3(0.0, 2.26, 1.36), Vector3(4.20, 0.08, 0.07), _mats["gold_trim"])
	# Hanging lantern & cloth merchant pennant
	_add_cyl_mesh(root, Vector3(1.25, 2.28, 1.15), 0.015, 0.015, 0.40, _mats["wood_dark"])
	_add_cyl_mesh(root, Vector3(1.25, 2.04, 1.15), 0.13, 0.13, 0.28, _mats["lantern_glow"])
	_add_box_mesh(root, Vector3(-1.38, 2.04, 1.25), Vector3(0.42, 0.72, 0.05), _mats["cloth_ochre"])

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
	_spawn_packed_model(root, "res://assets/models3d/village/Prop_Crate.gltf", Vector3(-0.45, 0.0, 0.0), 0.3, Vector3(0.95, 0.95, 0.95), Color(0.82, 0.77, 0.68))
	_spawn_packed_model(root, "res://assets/models3d/village/Prop_Crate.gltf", Vector3(0.45, 0.0, 0.35), -0.2, Vector3(0.82, 0.82, 0.82), Color(0.74, 0.70, 0.62))
	_spawn_packed_model(root, "res://assets/models3d/village/Prop_Crate.gltf", Vector3(-0.05, 0.88, 0.15), 0.55, Vector3(0.72, 0.72, 0.72), Color(0.82, 0.77, 0.68))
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

	# Frame BachThuVuongArena with ancient ruined alcoves, low stone walls, hanging vines & south stair entrance
	_spawn_packed_model(arena, "res://assets/models3d/ruins/MR_Temple_Stair.gltf", Vector3(0.0, 0.10, 15.5), 0.0, Vector3(0.68, 0.48, 0.58), Color(0.74, 0.78, 0.74))
	_spawn_packed_model(arena, "res://assets/models3d/ruins/MR_Alcove.gltf", Vector3(-15.8, 0.55, 0.0), PI * 0.5, Vector3(0.55, 0.55, 0.55), Color(0.70, 0.75, 0.72))
	_spawn_packed_model(arena, "res://assets/models3d/ruins/MR_Alcove.gltf", Vector3(15.8, 0.55, 0.0), -PI * 0.5, Vector3(0.55, 0.55, 0.55), Color(0.70, 0.75, 0.72))
	_spawn_packed_model(arena, "res://assets/models3d/ruins/MR_Wall_Short.gltf", Vector3(-9.5, 0.45, 13.0), 0.55, Vector3(0.55, 0.50, 0.55), Color(0.72, 0.76, 0.72))
	_spawn_packed_model(arena, "res://assets/models3d/ruins/MR_Wall_Short.gltf", Vector3(9.5, 0.45, 13.0), -0.55, Vector3(0.55, 0.50, 0.55), Color(0.72, 0.76, 0.72))
	_spawn_packed_model(arena, "res://assets/models3d/village/Prop_Vine2.gltf", Vector3(-15.2, 1.8, 1.2), PI * 0.5, Vector3(0.9, 0.9, 0.9), Color(0.56, 0.70, 0.54))
	_spawn_packed_model(arena, "res://assets/models3d/village/Prop_Vine2.gltf", Vector3(15.2, 1.8, -1.2), -PI * 0.5, Vector3(0.9, 0.9, 0.9), Color(0.56, 0.70, 0.54))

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
		# Keep the Thanh Mao expansion pockets clear of random pines/boulders.
		if Vector2(mx - 4.0, mz + 45.0).length() < 10.5:
			continue
		if Vector2(mx - 15.0, mz + 57.0).length() < 8.5:
			continue
		if Vector2(mx + 27.0, mz + 52.0).length() < 8.0:
			continue
		if _is_prop_spot_clear(mx, mz, 3.0):
			if _rng.randf() < 0.72:
				_create_pine_tree(holder, Vector3(mx, get_terrain_height(mx, mz), mz), _rng.randf_range(0.95, 1.5))
			else:
				_create_boulder(holder, Vector3(mx, get_terrain_height(mx, mz), mz), _rng.randf_range(1.1, 2.3), false)
	_build_thanh_mao_expansion(holder)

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

	# Twin monolithic cavern gateway + glowing jade-amber cave portal
	_spawn_packed_model(root, "res://assets/models3d/ruins/MR_Gateway_Double.gltf", Vector3(0.0, 0.85, 0.0), 0.0, Vector3(0.52, 0.52, 0.44), Color(0.65, 0.72, 0.68))
	_spawn_packed_model(root, "res://assets/models3d/ruins/MR_Column_Broken_Mid.gltf", Vector3(-5.2, 0.75, 2.8), 0.4, Vector3(0.52, 0.52, 0.52), Color(0.68, 0.74, 0.70))
	_spawn_packed_model(root, "res://assets/models3d/ruins/MR_Column_Broken_Mid.gltf", Vector3(5.2, 0.75, 2.8), -0.4, Vector3(0.52, 0.52, 0.52), Color(0.68, 0.74, 0.70))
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
		# Ambient village life: chatting students, stall vendors and customers,
		# a tea guest, a running child and the chicken granny.
		["student_a", "Cổ Nguyệt Thanh", "cultivator", "", 5.5, 32.6, true],
		["student_b", "Cổ Nguyệt Phong", "student", "", 6.7, 33.5, true],
		["herb_vendor", "Chị Liễu bán dược", "merchant", "", -6.2, 48.8, true],
		["herb_customer", "Khách mua dược", "cultivator", "", -8.1, 50.1, false],
		["gufood_vendor", "Lão Trần bán cổ thực", "merchant", "", 6.2, 48.8, true],
		["tea_guest", "Khách trà áo xanh", "waiter", "", 8.9, 37.4, true],
		["village_child", "Tiểu Đậu", "student", "", 3.4, 50.6, false],
		["chicken_granny", "Bà Năm", "elder", "", -6.2, 38.0, true],
		["academy_scribe", "Chấp sự học đường", "cultivator", "", -3.4, 30.6, true],
		["water_carrier", "Anh Tám gánh nước", "student", "", -5.0, 59.2, false],
		# Ngoai Trai
		["hunter", "Thợ săn lão Đỗ", "guard", "hunter", 40.5, 45.5, true],
		["scout1", "Tuần sơn Cổ Nguyệt", "guard", "guard", 53.0, 24.5, false],
		# Cho Duoi Chan Nui
		["peddler", "Thương nhân Vương", "merchant", "shop", -44.2, 45.0, true],
		["watchman", "Phu canh dưới núi", "guard", "guard", -49.5, 22.0, true],
		["market_0", "Khách bộ hành", "cultivator", "", -47.0, 54.0, false],
		["market_1", "Tiều phu", "guard", "", -52.0, 36.5, false],
		# Nui Thanh Mao
		["cavekeeper", "Lão nhân hái thuốc", "elder", "cave", -7.5, -42.0, true],
		["tm_patrol", "Tuần sơn Cổ Nguyệt Thanh", "guard", "thanh_mao_patrol", 2.7, -36.6, true],
		["tm_herb_girl", "Dược đồng Nguyệt Nhi", "cultivator", "moon_pond", -2.7, -41.6, true]
	]
	# Optional ambient behaviour per NPC id: facing, wander range, pace, size.
	var ambient_extras: Dictionary = {
		"student_a": {"face_yaw": 0.93},
		"student_b": {"face_yaw": -2.21},
		"herb_vendor": {"face_yaw": -0.85},
		"herb_customer": {"wander_radius": 1.6},
		"gufood_vendor": {"face_yaw": 0.85},
		"tea_guest": {"face_yaw": -2.25},
		"village_child": {"wander_radius": 4.2, "walk_speed": 3.5, "visual_scale": 0.78},
		"chicken_granny": {"face_yaw": -0.85},
		"academy_scribe": {"face_yaw": 0.55},
		"water_carrier": {"wander_radius": 2.4, "walk_speed": 1.7},
		"elder": {"face_yaw": 0.0},
		"merchant": {"face_yaw": -PI * 0.5},
		"waiter": {"face_yaw": 2.60},
	}
	for d in defs:
		var nx: float = float(d[4])
		var nz: float = float(d[5])
		var meta: Dictionary = {
			"id": str(d[0]),
			"name": str(d[1]),
			"role": str(d[2]),
			"special": str(d[3]),
			"pos": Vector3(nx, get_walkable_height(nx, nz), nz),
			"stationary": bool(d[6])
		}
		if ambient_extras.has(str(d[0])):
			meta.merge(ambient_extras[str(d[0])])
		npcs_meta.append(meta)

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
		["res_clue_2", "clue", true, 4.5, -90.0],
		["res_tm_herb_pond", "herb", true, 6.8, -39.7],
		["res_tm_herb_grove", "herb", false, -19.9, -46.0],
		["res_tm_ore_cave", "ore", true, 14.2, -55.6],
		["res_tm_clue_shrine", "clue", false, -25.2, -49.8],
		["res_tm_herb_pond_north", "herb", false, 4.0, -51.8]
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
	root.name = "BambooClump"
	root.position = pos
	parent.add_child(root)

	# Keep one independently culled mesh per clump. Stems, nodes and leaf
	# fans all follow the same leaning axis, with no detached rings.
	var batch := SceneryBatch.new()
	var tallest := 0.0
	for i in range(4):
		var angle := float(i) * TAU / 4.0 + _rng.randf_range(-0.35, 0.35)
		var foot := Vector3(cos(angle), 0.0, sin(angle)) * 0.27
		var height := _rng.randf_range(5.0, 7.6)
		tallest = maxf(tallest, height)
		var lean := Vector3(sin(angle), 0.0, -cos(angle)) * 0.085
		var stem := Basis.from_euler(lean) * Vector3.UP * height
		batch.cylinder(foot + stem * 0.5, 0.07, 0.12, height, _mats.bamboo_stalk, lean, 7)
		for j in range(1, 6):
			var t := float(j) / 6.0
			var radius := lerpf(0.14, 0.09, t)
			batch.cylinder(foot + stem * t, radius, radius, 0.065, _mats.bamboo_node, lean, 7)
		for level in range(3):
			var pivot := foot + stem * (1.0 - level / 6.0)
			var count := 4 if level == 0 else 3
			for k in range(count):
				var yaw := angle + level * 1.31 + k * TAU / count
				var mat: Material = _mats.bamboo_leaf_dark if (level + k) % 3 == 0 else _mats.bamboo_leaf
				_add_bamboo_leaf_spray(batch, pivot, yaw, 1.24 - level * 0.12, mat)
	batch.commit(root)

	# Stems lean away from the group center above head height.
	var body := SceneryCollision.trunk(root, 0.55, 2.0)
	_add_cyl_collider(body, Vector3.UP * (1.0 + tallest * 0.5), 0.88, tallest - 2.0)

func _add_bamboo_leaf_spray(batch: SceneryBatch, pivot: Vector3, yaw: float, reach: float, mat: Material) -> void:
	var axis := Vector3(cos(yaw), 0.0, sin(yaw))
	var side := axis.cross(Vector3.UP)
	var twig := axis * reach * 0.48
	batch.cylinder(pivot + twig * 0.5, 0.012, 0.025, twig.length(), _mats.bamboo_stalk, Vector3(0.0, -yaw, -PI * 0.5), 4)
	for fan in range(-2, 3):
		var spread := absf(float(fan)) * 0.41
		var base := pivot + twig * (1.0 - spread * 0.8)
		var along := axis * (0.66 - 0.2 * spread) + side * fan * 0.16
		var tip := base + (along - Vector3.UP * (0.40 + spread * 0.14)) * reach
		var mid := base + (along * 0.42 - Vector3.UP * 0.09) * reach
		var width := along.cross(Vector3.UP).normalized() * 0.084 * reach
		batch.triangle(base, mid - width, tip, mat)
		batch.triangle(base, tip, mid + width, mat)

func _create_pine_tree(parent: Node3D, pos: Vector3, tree_scale: float, with_collider: bool = true) -> void:
	if _pine_mesh == null:
		var batch := SceneryBatch.new()
		batch.cylinder(Vector3(0.0, 2.0, 0.0), 0.18, 0.36, 4.2, _mats.wood_dark, Vector3(0.03, 0.0, -0.04), 7)
		# Stagger the tips on each successive whorl of branches.
		for level in range(4):
			var center := Vector3(0.0, 2.12 + level * 1.18, 0.0)
			var radius := 1.95 - level * 0.39
			var tip := center + Vector3.UP * (2.36 - level * 0.28)
			var ring := PackedVector3Array()
			for i in range(16):
				var angle := i * TAU / 16 + level * 0.42
				var edge := Vector3(cos(angle), 0.0, sin(angle)) * radius
				if i % 2 == 1:
					edge = edge * 0.72 + Vector3.UP * 0.29
				ring.append(center + edge)
			for i in range(16):
				batch.triangle(tip, ring[i], ring[(i + 1) % 16], _mats.pine_leaf)
				batch.triangle(center, ring[(i + 1) % 16], ring[i], _mats.pine_leaf)
		_pine_mesh = batch.build()
	_place_tree(parent, pos, tree_scale, _pine_mesh, 0.48 if with_collider else 0.0)

func _create_broadleaf_tree(parent: Node3D, pos: Vector3, tree_scale: float) -> void:
	if _broadleaf_mesh == null:
		var batch := SceneryBatch.new()
		batch.cylinder(Vector3(0, 1.4, 0), 0.22, 0.40, 2.8, _mats.wood, Vector3.ZERO, 7)
		batch.cylinder(Vector3(0.45, 2.35, 0.22), 0.08, 0.14, 1.15, _mats.wood_dark, Vector3(0.25, 0, -0.58), 6)
		batch.cylinder(Vector3(-0.42, 2.40, -0.20), 0.08, 0.14, 1.10, _mats.wood_dark, Vector3(-0.22, 0, 0.56), 6)
		_add_foliage_cluster_puff(batch, Vector3(0, 2.85, 0), 1.85, 1.35, _mats.broad_leaf_dark)
		_add_foliage_cluster_puff(batch, Vector3(0.95, 2.95, 0.48), 1.25, 1.05, _mats.broad_leaf_dark)
		_add_foliage_cluster_puff(batch, Vector3(-0.88, 3.00, -0.42), 1.22, 1.05, _mats.broad_leaf_dark)
		_add_foliage_cluster_puff(batch, Vector3(-0.35, 3.55, 0.78), 1.32, 1.18, _mats.broad_leaf)
		_add_foliage_cluster_puff(batch, Vector3(0.55, 3.62, -0.62), 1.28, 1.15, _mats.broad_leaf)
		_add_foliage_cluster_puff(batch, Vector3(0.05, 4.18, 0.02), 1.38, 1.30, _mats.broad_leaf_bright)
		_add_foliage_cluster_puff(batch, Vector3(-0.25, 4.72, -0.12), 0.85, 0.92, _mats.broad_leaf_bright)
		_broadleaf_mesh = batch.build()
	_place_tree(parent, pos, tree_scale, _broadleaf_mesh, 0.50)

func _add_foliage_cluster_puff(batch: SceneryBatch, pos: Vector3, radius: float, height: float, mat: Material) -> void:
	var rot := Vector3(pos.z * 0.16, pos.y, -pos.x * 0.14)
	var axis := Basis.from_euler(rot) * Vector3.UP * height
	batch.cylinder(pos + axis * 0.25, radius * 0.24, radius, height * 0.5, mat, rot, 6)
	batch.cylinder(pos - axis * 0.19, radius, radius * 0.35, height * 0.38, mat, rot, 6)

func _place_tree(parent: Node3D, pos: Vector3, tree_scale: float, mesh: Mesh, trunk_radius: float) -> void:
	var tree := MeshInstance3D.new()
	tree.mesh = mesh
	tree.position = pos
	tree.scale = Vector3.ONE * tree_scale
	tree.rotation.y = _rng.randf_range(0.0, TAU)
	parent.add_child(tree)
	if trunk_radius > 0.0:
		SceneryCollision.trunk(tree, trunk_radius, 4.1 if mesh == _pine_mesh else 2.8)

func _create_boulder(parent: Node3D, pos: Vector3, radius: float, mossy: bool) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = _rng.randf_range(0.0, TAU)
	parent.add_child(root)

	var mat: Material = _mats["stone"] if mossy else _mats["stone_dark"]
	# Sculpted faceted wuxia rock blocks (craggy 5/6-sided tapered prisms instead of smooth spheres)
	_add_cyl_mesh(root, Vector3(0.0, radius * 0.42, 0.0), radius * 0.48, radius * 1.08, radius * 1.05, mat, Vector3(0.14, 0.2, -0.12), 5)
	_add_cyl_mesh(root, Vector3(radius * 0.65, radius * 0.26, radius * 0.28), radius * 0.26, radius * 0.62, radius * 0.70, _mats["stone_dark"], Vector3(-0.22, 0.8, 0.24), 5)
	_add_cyl_mesh(root, Vector3(-radius * 0.54, radius * 0.24, -radius * 0.36), radius * 0.22, radius * 0.52, radius * 0.62, _mats["stone"], Vector3(0.20, 1.3, -0.18), 6)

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
	_add_cyl_mesh(parent, pos, 0.17, 0.17, 0.36, _mats["lantern_glow"])
	_add_box_mesh(parent, pos + Vector3(0.0, 0.20, 0.0), Vector3(0.24, 0.06, 0.24), _mats["gold_trim"])
	_add_cone_mesh(parent, pos + Vector3(0.0, 0.30, 0.0), 0.28, 0.20, _mats["wood_dark"])
	_add_cyl_mesh(parent, pos + Vector3(0.0, -0.26, 0.0), 0.02, 0.05, 0.18, _mats["cloth_red"])
	if add_omni:
		_add_omni_light(parent, pos, Color(1.0, 0.67, 0.29), 6.8, 0.52)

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
	var rot_y: float = atan2(dir.x, dir.y) + PI * 0.5
	var seg_count: int = maxi(1, panels)
	var seg_len: float = length / float(seg_count)
	var sx: float = clampf(seg_len / 2.2, 0.55, 1.25)
	for i in range(seg_count):
		var t: float = (float(i) + 0.5) / float(seg_count)
		var p2: Vector2 = a.lerp(b, t)
		var py: float = get_terrain_height(p2.x, p2.y)
		_spawn_packed_model(parent, "res://assets/models3d/village/Prop_WoodenFence_Single.gltf", Vector3(p2.x, py, p2.y), rot_y, Vector3(sx, 0.88, 0.85), Color(0.80, 0.74, 0.66))

func _create_stone_gate(parent: Node3D, pos: Vector3, rot_y: float, span: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	ClanHouse.build_gate(root, span, _mats)
	var half_s: float = span * 0.5
	for sx in [-half_s, half_s]:
		_add_lantern_head(root, Vector3(sx, 3.05, 0.72), false)
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		root.add_child(body)
		_add_box_collider(body, Vector3(sx, 2.0, 0.0), Vector3(1.05, 4.2, 1.05), Vector3.ZERO)

func _add_box_mesh(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> void:
	var m := BoxMesh.new()
	m.size = size
	var inst := MeshInstance3D.new()
	inst.mesh = m
	inst.material_override = mat
	inst.position = pos
	inst.rotation = rot
	parent.add_child(inst)

func _add_cyl_mesh(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, height: float, mat: Material, rot: Vector3 = Vector3.ZERO, segs: int = 10) -> void:
	var m := CylinderMesh.new()
	m.rings = 0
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

func _add_cone_mesh(parent: Node3D, pos: Vector3, bot_r: float, height: float, mat: Material, segs: int = 10) -> void:
	_add_cyl_mesh(parent, pos, 0.02, bot_r, height, mat, Vector3.ZERO, segs)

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

func _build_wuxia_ground_dressing() -> void:
	var holder := Node3D.new()
	holder.name = "WuxiaGroundDressing"
	add_child(holder)

	# Stylized grass tufts & wildflower patches outside roads, river, and arenas (zero colliders)
	for _i in range(110):
		var gx: float = _rng.randf_range(-94.0, 94.0)
		var gz: float = _rng.randf_range(-90.0, 90.0)
		if not _is_prop_spot_clear(gx, gz, 2.0):
			continue
		var gy: float = get_terrain_height(gx, gz)
		if gy < WATER_LEVEL + 0.18:
			continue
		var tuft := Node3D.new()
		tuft.position = Vector3(gx, gy, gz)
		tuft.rotation.y = _rng.randf_range(0.0, TAU)
		holder.add_child(tuft)
		for b_i in range(3):
			var ba: float = float(b_i) * TAU / 3.0
			_add_cone_mesh(tuft, Vector3(cos(ba) * 0.16, 0.22, sin(ba) * 0.16), 0.13, 0.48, _mats["grass_tuft"])
		if _rng.randf() < 0.34:
			var f_mat: Material = _mats["flower_gold"] if _rng.randf() < 0.55 else _mats["flower_plum"]
			_add_sphere_mesh(tuft, Vector3(0.08, 0.36, -0.05), 0.10, f_mat)
			_add_sphere_mesh(tuft, Vector3(-0.10, 0.30, 0.09), 0.08, f_mat)

	# Riverside reed clusters along water edge (outside bridge approaches)
	for rz_i in range(28):
		var rz: float = -48.0 + float(rz_i) * 5.0
		if absf(rz - BRIDGE_Z_SOUTH) < 5.5 or absf(rz - BRIDGE_Z_NORTH) < 5.5:
			continue
		var rcx: float = get_river_center_x(rz)
		var side: float = -1.0 if (rz_i % 2 == 0) else 1.0
		var rx: float = rcx + side * _rng.randf_range(5.6, 6.8)
		var ry: float = get_terrain_height(rx, rz)
		if ry < WATER_LEVEL - 0.05:
			continue
		for k in range(3):
			_add_cyl_mesh(holder, Vector3(rx + float(k - 1) * 0.22, ry + 0.55, rz + float(k % 2) * 0.18), 0.02, 0.05, 1.15, _mats["bamboo_stalk"])

func _build_mist_drifts() -> void:
	var holder := Node3D.new()
	holder.name = "CoPhongMistDrifts"
	add_child(holder)
	var mist_mat: Material = WuxiaStyleScript.make_mist_ribbon_material()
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

func _build_herb_garden_and_signposts(parent: Node3D) -> void:
	var garden := Node3D.new()
	garden.name = "HerbGarden"
	var gx: float = -11.5
	var gz: float = 51.0
	garden.position = Vector3(gx, get_terrain_height(gx, gz), gz)
	parent.add_child(garden)

	for row in [-1.1, 1.1]:
		_add_box_mesh(garden, Vector3(0.0, 0.14, row), Vector3(4.6, 0.24, 1.25), _mats["wood_dark"])
		for cx in [-1.6, -0.5, 0.6, 1.7]:
			_add_cone_mesh(garden, Vector3(cx, 0.45, row), 0.22, 0.48, _mats["bamboo_leaf"])
			_add_sphere_mesh(garden, Vector3(cx, 0.62, row), 0.12, _mats["flower_gold"] if cx > 0.0 else _mats["flower_plum"])

	_create_fence_line(parent, Vector2(gx - 2.8, gz - 2.3), Vector2(gx + 2.8, gz - 2.3), 4)
	_create_fence_line(parent, Vector2(gx - 2.8, gz + 2.3), Vector2(gx + 2.8, gz + 2.3), 4)

	var sign_coords: Array[Array] = [
		[Vector2(5.2, 16.5), 0.2],
		[Vector2(26.0, 42.5), -0.8],
		[Vector2(-26.0, 43.5), 0.8]
	]
	for sc in sign_coords:
		var sp: Vector2 = sc[0]
		var sroot := Node3D.new()
		sroot.position = Vector3(sp.x, get_terrain_height(sp.x, sp.y), sp.y)
		sroot.rotation.y = float(sc[1])
		parent.add_child(sroot)
		_add_cyl_mesh(sroot, Vector3(0.0, 1.05, 0.0), 0.08, 0.10, 2.1, _mats["wood_dark"])
		_add_box_mesh(sroot, Vector3(0.28, 1.82, 0.0), Vector3(1.15, 0.26, 0.08), _mats["wood"], Vector3(0.0, 0.0, 0.06))
		_add_box_mesh(sroot, Vector3(-0.22, 1.48, 0.0), Vector3(1.05, 0.24, 0.08), _mats["wood"], Vector3(0.0, 0.0, -0.05))
		_add_box_mesh(sroot, Vector3(0.24, 1.16, 0.0), Vector3(0.95, 0.22, 0.08), _mats["wood_dark"])
		SceneryCollision.trunk(sroot, 0.12, 2.1)

func _build_river_pier_and_waterfall(parent: Node3D) -> void:
	# Wooden pier + moored rowboat on south stretch (z = 68)
	var pier_z: float = 68.0
	var rcx: float = get_river_center_x(pier_z)
	var pier := Node3D.new()
	pier.name = "SouthRiverPier"
	pier.position = Vector3(rcx - 5.2, WATER_LEVEL, pier_z)
	parent.add_child(pier)

	_add_box_mesh(pier, Vector3(2.2, 0.42, 0.0), Vector3(6.2, 0.22, 3.0), _mats["wood"])
	for px in [-0.4, 2.2, 4.8]:
		for pz in [-1.25, 1.25]:
			_add_cyl_mesh(pier, Vector3(px, 0.15, pz), 0.14, 0.16, 1.45, _mats["wood_dark"])
	for rx in [0.9, 3.5]:
		_spawn_packed_model(pier, "res://assets/models3d/village/Prop_WoodenFence_Single.gltf", Vector3(rx, 0.52, -1.32), 0.0, Vector3(1.05, 0.75, 0.75), Color(0.80, 0.74, 0.66))
		_spawn_packed_model(pier, "res://assets/models3d/village/Prop_WoodenFence_Single.gltf", Vector3(rx, 0.52, 1.32), PI, Vector3(1.05, 0.75, 0.75), Color(0.80, 0.74, 0.66))
	_add_cyl_mesh(pier, Vector3(4.9, 1.35, -1.25), 0.08, 0.09, 2.1, _mats["wood_dark"])
	_add_box_mesh(pier, Vector3(4.9, 2.15, -1.25), Vector3(0.26, 0.34, 0.26), _mats["lantern_glow"])
	_add_omni_light(pier, Vector3(4.9, 2.2, -1.25), Color(1.0, 0.72, 0.32), 11.0, 0.75)

	# Moored wooden rowboat with tapered prow/stern, gunwales, benches & oar
	var boat := Node3D.new()
	boat.name = "RiverRowboat"
	boat.position = Vector3(rcx - 0.6, WATER_LEVEL + 0.08, pier_z + 2.8)
	boat.rotation.y = 0.35
	parent.add_child(boat)
	_add_box_mesh(boat, Vector3(0.0, 0.12, 0.0), Vector3(2.2, 0.18, 1.05), _mats["wood_dark"])
	_add_box_mesh(boat, Vector3(0.0, 0.28, 0.55), Vector3(2.3, 0.24, 0.10), _mats["wood"], Vector3(-0.18, 0.0, 0.0))
	_add_box_mesh(boat, Vector3(0.0, 0.28, -0.55), Vector3(2.3, 0.24, 0.10), _mats["wood"], Vector3(0.18, 0.0, 0.0))
	_add_cyl_mesh(boat, Vector3(1.38, 0.24, 0.0), 0.10, 0.52, 0.72, _mats["wood_dark"], Vector3(0.0, 0.0, -PI * 0.5), 6)
	_add_cyl_mesh(boat, Vector3(-1.32, 0.24, 0.0), 0.16, 0.52, 0.62, _mats["wood_dark"], Vector3(0.0, 0.0, PI * 0.5), 6)
	_add_box_mesh(boat, Vector3(-0.35, 0.28, 0.0), Vector3(0.28, 0.06, 0.96), _mats["wood"])
	_add_box_mesh(boat, Vector3(0.42, 0.28, 0.0), Vector3(0.28, 0.06, 0.96), _mats["wood"])
	_add_cyl_mesh(boat, Vector3(0.15, 0.38, 0.28), 0.03, 0.03, 1.85, _mats["wood_dark"], Vector3(0.0, 0.12, PI * 0.46), 6)

	# Lily pad clusters on calm river water
	for lp_i in range(10):
		var lz: float = 55.0 + float(lp_i) * 2.2
		var lcx: float = get_river_center_x(lz) + _rng.randf_range(-2.6, 2.6)
		_add_cyl_mesh(parent, Vector3(lcx, WATER_LEVEL + 0.03, lz), 0.42, 0.42, 0.04, _mats["bamboo_leaf"], Vector3.ZERO, 8)

	# Cascading waterfall down tiered mossy rock cliff at north river bend (z = -34)
	var wf_z: float = -34.0
	var wf_x: float = get_river_center_x(wf_z) + 5.8
	var wf := Node3D.new()
	wf.name = "EastCliffWaterfall"
	wf.position = Vector3(wf_x, WATER_LEVEL, wf_z)
	parent.add_child(wf)
	var cliff := StaticBody3D.new()
	cliff.collision_mask = 0
	wf.add_child(cliff)
	_add_cyl_collider(cliff, Vector3(1.5, 2.7, 0.0), 1.96, 5.6)
	_add_cyl_mesh(wf, Vector3(1.5, 2.7, 0.0), 1.4, 2.3, 5.6, _mats["stone_moss"], Vector3(0.05, 0.4, -0.06), 7)
	_add_cyl_mesh(wf, Vector3(0.75, 1.3, -1.15), 0.9, 1.5, 2.8, _mats["stone_moss"], Vector3(-0.12, 0.9, 0.10), 6)
	_add_cyl_mesh(wf, Vector3(0.75, 1.1, 1.15), 0.85, 1.45, 2.4, _mats["stone_moss"], Vector3(0.14, -0.7, 0.08), 6)
	_spawn_packed_model(wf, "res://assets/models3d/village/Prop_Vine1.gltf", Vector3(0.45, 3.2, -1.1), 0.4, Vector3(0.95, 0.95, 0.95), Color(0.56, 0.70, 0.54))
	_spawn_packed_model(wf, "res://assets/models3d/village/Prop_Vine1.gltf", Vector3(0.45, 2.9, 1.1), -0.4, Vector3(0.90, 0.90, 0.90), Color(0.56, 0.70, 0.54))
	_add_box_mesh(wf, Vector3(0.05, 2.55, 0.0), Vector3(0.28, 4.9, 1.75), _mats["cave_jade"], Vector3(0.0, 0.0, 0.24))
	_add_box_mesh(wf, Vector3(-0.18, 1.90, 0.15), Vector3(0.20, 3.4, 1.15), _mats["plaster"], Vector3(0.0, 0.0, 0.30))
	_add_cyl_mesh(wf, Vector3(-0.95, 0.08, 0.0), 1.4, 1.85, 0.14, _mats["plaster"])

func _spawn_packed_model(parent: Node3D, path: String, pos: Vector3, rot_y: float, scale_vec: Vector3, tint: Color = Color.WHITE) -> Node3D:
	var packed: PackedScene = _model_cache.get(path) as PackedScene
	if packed == null:
		if not ResourceLoader.exists(path):
			return null
		packed = load(path) as PackedScene
		if packed == null:
			return null
		_model_cache[path] = packed
	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation.y = rot_y
	inst.scale = scale_vec
	parent.add_child(inst)
	WuxiaStyleScript.style_model(inst, _mats, tint)
	SceneryCollision.packed_prop(inst, path)
	return inst

# ---------------------------------------------------------------------------
# Thanh Mao Son expansion: moon pond terrace, bamboo grove, rock cave,
# ruined stone dais, trail signposts and lanterns. Built on the existing
# analytic terrain (no height/collision/save changes); a private RNG stream
# keeps every pre-existing random prop placement identical.
# ---------------------------------------------------------------------------

func _build_thanh_mao_expansion(parent: Node3D) -> void:
	var holder := Node3D.new()
	holder.name = "ThanhMaoExpansion"
	parent.add_child(holder)
	var saved_state: int = _rng.state
	_rng.seed = 20261226
	_build_tm_trailhead(holder)
	_build_tm_moon_pond(holder)
	_build_tm_bamboo_grove(holder)
	_build_tm_rock_cave(holder)
	_build_tm_ruined_dais(holder)
	_rng.state = saved_state

func _tm_ground(x: float, z: float) -> Vector3:
	return Vector3(x, get_terrain_height(x, z), z)

func _tm_signpost(parent: Node3D, pos: Vector3, rot_y: float, boards: Array) -> void:
	var root := Node3D.new()
	root.name = "ThanhMaoSignpost"
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root, true)
	_add_box_mesh(root, Vector3(0.0, 0.18, 0.0), Vector3(0.62, 0.36, 0.62), _mats["stone_dark"])
	_add_cyl_mesh(root, Vector3(0.0, 1.25, 0.0), 0.09, 0.12, 2.5, _mats["wood_dark"])
	_add_cone_mesh(root, Vector3(0.0, 2.68, 0.0), 0.34, 0.34, _mats["roof_jade"])
	for i in range(boards.size()):
		var y: float = 2.18 - float(i) * 0.46
		var tilt: float = 0.045 if i % 2 == 0 else -0.045
		_add_box_mesh(root, Vector3(0.0, y, 0.0), Vector3(4.30, 0.38, 0.09), _mats["wood"], Vector3(0.0, 0.0, tilt))
		_add_box_mesh(root, Vector3(0.0, y + 0.20, 0.0), Vector3(4.33, 0.045, 0.10), _mats["gold_trim"], Vector3(0.0, 0.0, tilt))
		var lbl := Label3D.new()
		lbl.text = str(boards[i])
		lbl.font_size = 38
		lbl.pixel_size = 0.0070
		lbl.modulate = Color(0.98, 0.93, 0.78)
		lbl.outline_modulate = Color(0.10, 0.07, 0.04)
		lbl.outline_size = 6
		lbl.position = Vector3(0.0, y, 0.17)
		lbl.rotation.z = tilt
		root.add_child(lbl)
	SceneryCollision.trunk(root, 0.16, 2.5)

func _build_tm_trailhead(holder: Node3D) -> void:
	# Junction where the switchback leaves the north gate avenue.
	_tm_signpost(holder, _tm_ground(-1.2, -34.8), 0.12, [
		"Đỉnh Bách Thú · phía bắc",
		"Đầm Nguyệt Quang · phía đông",
		"Cổ Nguyệt Sơn Trại · phía nam",
	])
	# Carved milestone naming the mountain, facing travellers from the clan.
	var stone := Node3D.new()
	stone.name = "ThanhMaoMilestone"
	stone.position = _tm_ground(-3.4, -32.6)
	stone.rotation.y = 0.18
	holder.add_child(stone)
	_add_cyl_mesh(stone, Vector3(0.0, 0.85, 0.0), 0.52, 0.78, 1.9, _mats["stone"], Vector3(0.03, 0.0, -0.04), 6)
	_add_cyl_mesh(stone, Vector3(0.0, 0.12, 0.0), 0.95, 1.12, 0.30, _mats["stone_moss"], Vector3.ZERO, 8)
	var lbl := Label3D.new()
	lbl.text = "THANH MAO\nSƠN"
	lbl.font_size = 44
	lbl.pixel_size = 0.0060
	lbl.modulate = Color(0.90, 0.97, 0.88)
	lbl.outline_modulate = Color(0.05, 0.10, 0.07)
	lbl.outline_size = 7
	lbl.position = Vector3(0.0, 1.05, 0.74)
	stone.add_child(lbl)
	SceneryCollision.trunk(stone, 0.72, 1.9)
	# Stone lanterns pacing the switchback so the ascent reads at dusk.
	for spec in [[-38.0, 3.4], [-46.0, 3.4], [-50.0, -3.4], [-54.0, 3.4]]:
		var lz: float = float(spec[0])
		var lx: float = get_mountain_trail_x(lz) + float(spec[1])
		_create_lantern_post(holder, _tm_ground(lx, lz), false)

func _build_tm_moon_pond(holder: Node3D) -> void:
	# Raised clan-built basin: the retaining wall absorbs the slope, so the
	# water stays level without touching analytic terrain heights.
	var center := Vector2(4.0, -45.0)
	var cy: float = get_terrain_height(center.x, center.y)
	var root := Node3D.new()
	root.name = "DamNguyetQuang"
	root.position = Vector3(center.x, cy, center.y)
	holder.add_child(root)
	_add_cyl_mesh(root, Vector3(0.0, -0.25, 0.0), 4.70, 5.35, 2.0, _mats["stone_moss"], Vector3.ZERO, 18)
	_add_cyl_mesh(root, Vector3(0.0, 0.68, 0.0), 4.88, 4.88, 0.22, _mats["stone"], Vector3.ZERO, 18)
	_add_cyl_mesh(root, Vector3(0.0, 0.76, 0.0), 4.38, 4.38, 0.12, _mats["stone_dark"], Vector3.ZERO, 18)
	var water_mat: Material = _make_mat(Color(0.07, 0.42, 0.45), 0.32, 0.0, Color(0.05, 0.40, 0.42), 0.38, "crystal")
	_add_cyl_mesh(root, Vector3(0.0, 0.84, 0.0), 4.30, 4.30, 0.07, water_mat, Vector3.ZERO, 18)
	# Pale moon reflection disc drifting on the jade water.
	var moon_mat: Material = _make_mat(Color(0.92, 0.95, 0.86), 0.30, 0.0, Color(0.80, 0.85, 0.72), 0.55, "crystal")
	_add_cyl_mesh(root, Vector3(-0.9, 0.90, -0.7), 1.12, 1.12, 0.03, moon_mat, Vector3.ZERO, 18)
	_add_cyl_mesh(root, Vector3(1.7, 0.895, 1.5), 0.55, 0.55, 0.03, moon_mat, Vector3.ZERO, 14)
	var garden := Garden.new(7331)
	garden.lotus(Vector3(2.1, 0.92, -1.6))
	garden.lotus(Vector3(-2.5, 0.92, 1.8))
	garden.lotus(Vector3(0.4, 0.92, 2.9))
	# Rushes and blooms hug the outer foot of the retaining wall.
	for i in range(22):
		var ang: float = float(i) * TAU / 22.0 + 0.14
		var wx: float = center.x + cos(ang) * 5.55
		var wz: float = center.y + sin(ang) * 5.55
		var local := Vector3(wx - center.x, get_terrain_height(wx, wz) - cy - 0.12, wz - center.y)
		garden.tussock(local, 0.55, true)
		if i % 3 == 0:
			garden.bloom(local + Vector3.UP * 0.52, 0.16, i % 2 == 0)
	garden.commit(root, "MoonPondLotus")
	# Reeds rising from the inner rim.
	for i in range(9):
		var ang2: float = 0.6 + float(i) * 0.62
		var rx: float = cos(ang2) * 3.95
		var rz: float = sin(ang2) * 3.95
		_add_cyl_mesh(root, Vector3(rx, 1.25, rz), 0.018, 0.045, 0.95, _mats["bamboo_stalk"], Vector3(sin(ang2) * 0.08, 0.0, cos(ang2) * 0.08), 5)
		_add_cyl_mesh(root, Vector3(rx, 1.78, rz), 0.05, 0.07, 0.22, _mats["wood_dark"], Vector3.ZERO, 5)
	_add_omni_light(root, Vector3(0.0, 2.3, 0.0), Color(0.62, 0.85, 0.95), 11.0, 0.50)
	var body := StaticBody3D.new()
	body.name = "MoonPondCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_add_cyl_collider(body, Vector3(0.0, 0.1, 0.0), 4.78, 2.4)
	# South approach: stepping stones, lanterns, signpost and mossy boulders
	# buttressing the downhill face of the terrace.
	for i in range(5):
		var sx: float = -2.4 + float(i) * 1.25
		var sz: float = -38.6 - float(i) * 0.55
		var sp := _tm_ground(sx, sz)
		_add_cyl_mesh(holder, sp + Vector3.UP * 0.05, 0.58, 0.68, 0.16, _mats["stone"], Vector3.ZERO, 8)
	_create_lantern_post(holder, _tm_ground(-0.7, -40.9), true)
	_create_lantern_post(holder, _tm_ground(8.7, -40.9), false)
	_tm_signpost(holder, _tm_ground(0.3, -38.9), 0.30, ["Đầm Nguyệt Quang", "Nguyệt Quang Cổ tu luyện"])
	_create_boulder(holder, _tm_ground(-0.6, -42.6), 1.05, true)
	_create_boulder(holder, _tm_ground(8.9, -43.4), 1.25, true)
	_create_boulder(holder, _tm_ground(4.2, -39.3), 0.80, true)
	# Bamboo ring sheltering the pond, open toward the south approach.
	for spec in [[-6.9, -2.6], [-5.4, -5.6], [-1.8, -7.4], [2.2, -7.6], [5.8, -5.8], [7.4, -2.2], [7.6, 1.8], [-7.5, 1.4]]:
		var bx: float = center.x + float(spec[0])
		var bz: float = center.y + float(spec[1])
		_create_bamboo_clump(holder, _tm_ground(bx, bz))

func _build_tm_bamboo_grove(holder: Node3D) -> void:
	# Trúc Lâm flanking the switchback: dense west wall, sparse east screen
	# between the trail and the moon pond.
	var grove := Node3D.new()
	grove.name = "TrucLamThanhMao"
	holder.add_child(grove)
	for spec in [[-49.0, -13.5], [-52.0, -13.0], [-55.0, -13.8], [-58.0, -12.6], [-48.5, 11.5], [-52.5, 11.0]]:
		var gz: float = float(spec[0])
		var gx: float = get_mountain_trail_x(gz) + float(spec[1])
		_create_bamboo_clump(grove, _tm_ground(gx, gz))
	# Fallen culms and fresh shoots at the grove edge (no colliders).
	for spec in [[-33.5, -56.5, 0.7], [-31.8, -58.2, -0.4]]:
		var fp := _tm_ground(float(spec[0]), float(spec[1]))
		_add_cyl_mesh(grove, fp + Vector3.UP * 0.14, 0.07, 0.10, 4.6, _mats["bamboo_stalk"], Vector3(PI * 0.5, float(spec[2]), 0.0), 7)
		for j in range(3):
			var shoot := fp + Vector3(-0.7 + float(j) * 0.7, 0.30, 0.55 - float(j) * 0.3)
			_add_cone_mesh(grove, shoot, 0.16, 0.62, _mats["bamboo_leaf"])

func _build_tm_rock_cave(holder: Node3D) -> void:
	# Shallow rock cave east of the upper switchback; the mouth stays open so
	# the ore vein inside can be reached on foot.
	var root := Node3D.new()
	root.name = "HangDaNguyetQuang"
	root.position = _tm_ground(15.0, -57.0)
	root.rotation.y = -0.50
	holder.add_child(root)
	_spawn_packed_model(root, "res://assets/models3d/ruins/MR_Gateway_Small.gltf", Vector3(0.0, 0.55, 0.0), 0.0, Vector3(0.50, 0.50, 0.44), Color(0.64, 0.71, 0.67))
	_add_box_mesh(root, Vector3(0.0, 2.1, -1.7), Vector3(3.7, 4.4, 1.1), _make_mat(Color(0.035, 0.045, 0.055), 0.98))
	_spawn_packed_model(root, "res://assets/models3d/ruins/MR_Column_Broken_Low.gltf", Vector3(-3.1, 0.45, 1.7), 0.4, Vector3(0.5, 0.5, 0.5), Color(0.68, 0.74, 0.70))
	_spawn_packed_model(root, "res://assets/models3d/ruins/MR_Column_Broken_Low.gltf", Vector3(3.1, 0.45, 1.7), -0.4, Vector3(0.5, 0.5, 0.5), Color(0.68, 0.74, 0.70))
	_spawn_packed_model(root, "res://assets/models3d/village/Prop_Vine1.gltf", Vector3(-2.2, 2.0, 0.6), 0.3, Vector3(0.9, 0.9, 0.9), Color(0.55, 0.68, 0.52))
	_spawn_packed_model(root, "res://assets/models3d/village/Prop_Vine2.gltf", Vector3(2.2, 1.9, 0.6), -0.3, Vector3(0.9, 0.9, 0.9), Color(0.55, 0.68, 0.52))
	# Jade crystal clusters glowing in the cave mouth.
	for spec in [[-1.55, 0.55], [1.6, 0.35], [-1.15, -0.5]]:
		var cx: float = float(spec[0])
		var cz: float = float(spec[1])
		_add_cone_mesh(root, Vector3(cx, 0.55, cz), 0.34, 1.15, _mats["cave_jade"], 6)
		_add_cone_mesh(root, Vector3(cx + 0.34, 0.36, cz + 0.18), 0.22, 0.72, _mats["cave_jade"], 6)
		_add_cone_mesh(root, Vector3(cx - 0.30, 0.28, cz - 0.14), 0.17, 0.56, _mats["pool_jade"], 6)
	# Stone slabs paving the mouth.
	for i in range(3):
		_add_cyl_mesh(root, Vector3(-0.8 + float(i) * 0.8, 0.05, 1.9 - float(i) * 0.35), 0.52, 0.62, 0.14, _mats["stone"], Vector3.ZERO, 7)
	_add_omni_light(root, Vector3(0.0, 1.9, 0.9), Color(0.40, 0.90, 0.72), 8.5, 0.45)
	var body := StaticBody3D.new()
	body.name = "RockCaveCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_add_box_collider(body, Vector3(-2.55, 2.6, -0.2), Vector3(2.1, 5.6, 3.6), Vector3.ZERO)
	_add_box_collider(body, Vector3(2.55, 2.6, -0.2), Vector3(2.1, 5.6, 3.6), Vector3.ZERO)
	_add_box_collider(body, Vector3(0.0, 2.6, -1.9), Vector3(3.6, 5.6, 1.0), Vector3.ZERO)
	_create_boulder(holder, _tm_ground(11.4, -59.6), 1.45, true)
	_create_boulder(holder, _tm_ground(18.8, -54.6), 1.20, false)
	_tm_signpost(holder, _tm_ground(11.6, -53.6), -0.35, ["Hang Đá Nguyệt Quang", "Cẩn thận đá rơi"])

func _build_tm_ruined_dais(holder: Node3D) -> void:
	# Weathered clan dais west of the trail, half-swallowed by pine shade.
	var root := Node3D.new()
	root.name = "DaiDaCoThanhMao"
	root.position = _tm_ground(-27.0, -52.0)
	root.rotation.y = 0.42
	holder.add_child(root)
	# Buried foundation aprons absorb the slope so the dais sits in the
	# hillside instead of floating as a straight-edged slab.
	_add_box_mesh(root, Vector3(0.0, -0.85, 0.0), Vector3(12.6, 1.7, 10.2), _mats["stone_moss"])
	_add_box_mesh(root, Vector3(0.0, -0.42, 0.0), Vector3(11.2, 0.95, 8.9), _mats["stone_dark"])
	var platform := _spawn_packed_model(root, "res://assets/models3d/ruins/MR_Temple_Platform.gltf", Vector3(0.0, -0.38, 0.0), 0.0, Vector3(0.30, 0.28, 0.30), Color(0.70, 0.75, 0.71))
	if platform != null:
		for node in platform.find_children("*", "GeometryInstance3D", true, false):
			(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spawn_packed_model(root, "res://assets/models3d/ruins/MR_Alcove.gltf", Vector3(0.0, 0.05, -1.6), 0.0, Vector3(0.55, 0.55, 0.55), Color(0.68, 0.73, 0.69))
	_spawn_packed_model(root, "res://assets/models3d/ruins/MR_Column_Fallen.gltf", Vector3(2.6, 0.35, 1.9), 0.8, Vector3(0.5, 0.5, 0.5), Color(0.72, 0.76, 0.72))
	_spawn_packed_model(root, "res://assets/models3d/ruins/MR_Wall_Short.gltf", Vector3(-3.4, 0.45, 0.6), 1.25, Vector3(0.48, 0.46, 0.48), Color(0.70, 0.74, 0.70))
	_spawn_packed_model(root, "res://assets/models3d/village/Prop_Vine1.gltf", Vector3(-1.7, 1.6, -1.2), 0.25, Vector3(0.85, 0.85, 0.85), Color(0.55, 0.68, 0.52))
	_spawn_packed_model(root, "res://assets/models3d/village/Prop_Vine2.gltf", Vector3(1.8, 1.5, -1.2), -0.25, Vector3(0.85, 0.85, 0.85), Color(0.55, 0.68, 0.52))
	# Cold incense burner before the alcove.
	_add_cyl_mesh(root, Vector3(0.0, 0.45, 0.6), 0.42, 0.30, 0.55, _mats["bronze_lacquer"], Vector3.ZERO, 10)
	_add_cyl_mesh(root, Vector3(0.0, 0.76, 0.6), 0.36, 0.36, 0.08, _mats["stone_dark"], Vector3.ZERO, 10)
	for i in range(3):
		var ax: float = -0.14 + float(i) * 0.14
		_add_cyl_mesh(root, Vector3(ax, 1.05, 0.6), 0.014, 0.014, 0.55, _mats["cloth_red"], Vector3(0.06 * float(i - 1), 0.0, 0.05 * float(i - 1)), 4)
	var body := StaticBody3D.new()
	body.name = "RuinedDaisCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_add_box_collider(body, Vector3(0.0, 2.4, -1.7), Vector3(4.4, 5.2, 1.6), Vector3.ZERO)
	# Keep the hero from clipping under the platform edge / its shadow.
	_add_box_collider(body, Vector3(0.0, 0.35, 0.0), Vector3(10.4, 1.5, 8.2), Vector3.ZERO)
	# Rubble, moss and grass stitch every seam into the terrain; stepping
	# stones and ground detail fill the formerly empty foreground.
	var garden := Garden.new(9152)
	for spec in [[-32.2, -48.6, 0.85], [-29.5, -47.4, 0.62], [-26.4, -47.1, 0.78], [-23.4, -47.8, 0.66], [-21.6, -49.6, 0.9], [-21.9, -52.8, 0.7], [-32.6, -52.4, 0.95], [-30.8, -55.6, 0.72]]:
		_create_boulder(holder, _tm_ground(float(spec[0]), float(spec[1])), float(spec[2]), true)
	for i in range(30):
		var ang: float = float(i) * TAU / 30.0 + 0.11
		var gx: float = -27.0 + cos(ang) * (5.6 + 0.7 * sin(float(i) * 2.3))
		var gz: float = -52.0 + sin(ang) * (4.7 + 0.6 * cos(float(i) * 1.7))
		garden.tussock(Vector3(gx, get_terrain_height(gx, gz) - 0.05, gz), 0.5, i % 4 == 0)
		if i % 5 == 0:
			garden.bloom(Vector3(gx, get_terrain_height(gx, gz) + 0.42, gz), 0.14, i % 2 == 0)
	garden.commit(holder, "DaisGroundDetail")
	for i in range(6):
		var sx: float = -22.6 - float(i) * 0.72
		var sz: float = -46.4 - float(i) * 0.62
		_add_cyl_mesh(holder, _tm_ground(sx, sz) + Vector3.UP * 0.04, 0.55, 0.68, 0.15, _mats["stone"], Vector3.ZERO, 8)
	_create_lantern_post(holder, _tm_ground(-22.9, -48.0), false)
	# Signpost clear of the clue pickup prompt at (-25.2, -49.8).
	_tm_signpost(holder, _tm_ground(-20.9, -47.3), 0.50, ["Đài Đá Cổ", "Dấu Cổ liệu quanh đây"])
	_create_pine_tree(holder, _tm_ground(-31.5, -55.5), 1.25)
	_create_pine_tree(holder, _tm_ground(-22.8, -55.8), 1.05)
