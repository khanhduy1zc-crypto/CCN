extends Node2D
class_name AreaView021

const CHUNK_SIZE: int = 12
const TILE_HALF_WIDTH: float = 42.0
const TILE_HALF_HEIGHT: float = 24.0
const BLOCKED_TILES: Array[String] = ["W", "w", "X"]
const TileChunkScript: GDScript = preload("res://world/tile_chunk.gd")
const ProceduralPropFallbackScript: GDScript = preload("res://world/procedural_prop_fallback.gd")

@export var initial_area_id: String = ""

func _ready() -> void:
	if initial_area_id != "":
		load_map(initial_area_id)

var map_data: Dictionary = {}
var map_id: String = ""
var map_width: int = 0
var map_height: int = 0
var rows: Array = []
var tiles_by_char: Dictionary = {}
var textures: Dictionary = {}
var buildings: Array = []
var decorations: Array = []
var traversal_obstacles: Array = []
var traversal_settings: Dictionary = {}
var navigation: AStarGrid2D = AStarGrid2D.new()
var chunks: Array[TileChunk021] = []
var culled_timer: float = 0.0
# Test hook: pretend stage 4 binary props are absent (text-only checkout).
var force_procedural_prop_fallback: bool = false

func load_map(id: String) -> bool:
	var file_path: String = "res://data/maps/%s.json" % id
	if not FileAccess.file_exists(file_path):
		return false
	var file: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		return false
	var decoded: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not decoded is Dictionary:
		return false
	for child in get_children():
		child.queue_free()
	chunks.clear()
	map_data = decoded
	map_id = id
	map_width = int(map_data.get("width", 0))
	map_height = int(map_data.get("height", 0))
	var tile_data: Dictionary = map_data.get("tiles", {})
	rows = tile_data.get("rows", [])
	tiles_by_char = tile_data.get("legend", {})
	buildings = map_data.get("objects", {}).get("buildings", [])
	decorations = map_data.get("objects", {}).get("decorations", [])
	traversal_obstacles = map_data.get("objects", {}).get("traversal_obstacles", [])
	traversal_settings = map_data.get("traversal", {})
	for y in range(0, map_height, CHUNK_SIZE):
		for x in range(0, map_width, CHUNK_SIZE):
			var chunk: TileChunk021 = TileChunkScript.new()
			add_child(chunk)
			chunk.configure(self, Vector2i(x, y), Vector2i(mini(CHUNK_SIZE, map_width - x), mini(CHUNK_SIZE, map_height - y)))
			chunks.append(chunk)
	_setup_navigation()
	return true

func tile_world(cell: Vector2i) -> Vector2:
	return Vector2(float(cell.x - cell.y) * TILE_HALF_WIDTH, float(cell.x + cell.y) * TILE_HALF_HEIGHT)

func world_tile(where: Vector2) -> Vector2i:
	var cell_f: Vector2 = world_tile_f(where)
	return Vector2i(roundi(cell_f.x), roundi(cell_f.y))

func world_tile_f(where: Vector2) -> Vector2:
	var cx: float = where.x / (2.0 * TILE_HALF_WIDTH) + where.y / (2.0 * TILE_HALF_HEIGHT)
	var cy: float = where.y / (2.0 * TILE_HALF_HEIGHT) - where.x / (2.0 * TILE_HALF_WIDTH)
	return Vector2(cx, cy)

func tile_char(cell: Vector2i) -> String:
	if cell.x < 0 or cell.y < 0 or cell.x >= map_width or cell.y >= map_height:
		return "X"
	return str(rows[cell.y]).substr(cell.x, 1)

# v0.24.1: grounded seamless pixel terrain instead of individually outlined diamonds.
# Keep JSON legends and traversal flags unchanged (only visual texture selection).
const TERRAIN_PREFIX: Dictionary = {
	"grass": "grass", "forest": "forest", "dirt": "dirt",
	"road": "road", "mountain": "mountain", "water": "water"
}
const TERRAIN_COLORS: Dictionary = {
	"grass": Color8(63, 91, 59), "forest": Color8(48, 77, 53),
	"dirt": Color8(109, 90, 68), "road": Color8(104, 105, 93),
	"mountain": Color8(101, 103, 104), "water": Color8(46, 98, 119)
}

func terrain_kind(cell: Vector2i) -> String:
	var legacy: String = str(tiles_by_char.get(tile_char(cell), "grass_0"))
	var prefix: String = legacy.get_slice("_", 0)
	return prefix if TERRAIN_PREFIX.has(prefix) else "grass"

func terrain_fill_color(cell: Vector2i) -> Color:
	return TERRAIN_COLORS.get(terrain_kind(cell), Color8(63, 91, 59))

func tile_texture(cell: Vector2i) -> Texture2D:
	var kind: String = terrain_kind(cell)
	# Stable variants avoid re-randomisation when a chunk is culled/recreated.
	# No tile-edge black stroke; the world retains the exact same collision map.
	var seed: int = absi(cell.x * 73856093 ^ cell.y * 19349663 ^ map_id.hash())
	var key: String = "%s_%02d" % [kind, seed % 12]
	if textures.has(key):
		return textures[key]
	var path: String = "res://assets/terrain_v0241/%s.png" % key
	var tex: Texture2D = load(path) if FileAccess.file_exists(path) else texture_for_name(str(tiles_by_char.get(tile_char(cell), "grass_0")))
	textures[key] = tex
	return tex

# v0.25 RC1: visual-only environment art from approved user environment references.
# This dictionary intentionally does not modify the map JSON, collisions, NPCs or exits.
const ENVIRONMENT_V025: Dictionary = {
	"broadleaf_0": "old_tree", "broadleaf_1": "small_tree", 
	"cedar_0": "pine_tree", "pine_0": "pine_tree_moss", "bamboo_0": "bamboo_grove",
	"low_rock": "moss_boulder", "low_bush": "forest_bush",
	"cottage_0": "farmhouse", "cottage_1": "farmhouse_shaded", "cottage_2": "farmhouse_sunlit",
	"timber_1": "farmhouse_shaded", "warehouse_0": "ancestral_hall_dark",
	"courtyard_1": "ancestral_hall", "academy_1": "ancestral_hall",
	"shrine_1": "ancestral_hall_dark", "inn_0": "two_story_inn",
	"teahouse_0": "two_story_teahouse", "gu_shop_1": "herbal_shop",
	"smith_0": "herbal_shop_smith",
	# Stage 4 original props (tools/build_environment_stage4.py).
	"nguyet_dinh": "nguyet_dinh", "den_da": "den_da", "lau_say": "lau_say",
	"nguyet_thach": "nguyet_thach", "bien_chi": "bien_chi"
}

func uses_environment_v025(name: String) -> bool:
	return ENVIRONMENT_V025.has(name)

func terrain_chunk_asset(origin: Vector2i) -> String:
	return "res://assets/environment_v025/chunks/%s/%d_%d.png" % [map_id, origin.x, origin.y]

# The chunk's baked PNG was rendered at half resolution then expanded x2.
# Origin is the bounding rectangle of the same diamond centers as tile_world().
func terrain_chunk_draw_rect(origin: Vector2i, dimensions: Vector2i) -> Rect2:
	var px: float = float(origin.x - (origin.y + dimensions.y - 1)) * TILE_HALF_WIDTH - TILE_HALF_WIDTH
	var py: float = float(origin.x + origin.y) * TILE_HALF_HEIGHT - TILE_HALF_HEIGHT
	return Rect2(Vector2(px, py), Vector2(float(dimensions.x + dimensions.y) * TILE_HALF_WIDTH, float(dimensions.x + dimensions.y) * TILE_HALF_HEIGHT))

func uses_procedural_prop_fallback(name: String) -> bool:
	if not ProceduralPropFallbackScript.supports(name):
		return false
	if force_procedural_prop_fallback:
		return true
	var env_path: String = "res://assets/environment_v025/%s.png" % str(ENVIRONMENT_V025.get(name, name))
	return not FileAccess.file_exists(env_path)

func texture_for_name(name: String) -> Texture2D:
	var cache_key: String = name + "|procedural" if uses_procedural_prop_fallback(name) else name
	if textures.has(cache_key):
		return textures[cache_key]
	# Prefer the user-approved environment study; leave all other assets untouched.
	if uses_environment_v025(name):
		var env_path: String = "res://assets/environment_v025/%s.png" % str(ENVIRONMENT_V025[name])
		if not force_procedural_prop_fallback and FileAccess.file_exists(env_path):
			var env_tex: Texture2D = load(env_path)
			textures[cache_key] = env_tex
			return env_tex
		if ProceduralPropFallbackScript.supports(name):
			# Text-only checkout: rasterise the prop at runtime instead of
			# falling back to a grass tile. Same size/anchor as the PNG.
			var procedural_tex: Texture2D = ProceduralPropFallbackScript.texture_for(name)
			textures[cache_key] = procedural_tex
			return procedural_tex
	var location: String = "res://assets/%s.png" % name
	if not FileAccess.file_exists(location):
		location = "res://assets/grass_0.png"
	var tex: Texture2D = load(location)
	textures[cache_key] = tex
	return tex

func allows_aerial() -> bool:
	return bool(traversal_settings.get("allow_aerial", false))

func tile_traversal_flag(cell: Vector2i) -> String:
	if cell.x < 0 or cell.y < 0 or cell.x >= map_width or cell.y >= map_height:
		return "solid"
	var character: String = tile_char(cell)
	var terrain_flags: Dictionary = traversal_settings.get("terrain_flags", {})
	return str(terrain_flags.get(character, "solid" if character == "X" else ("shallow_water" if character in ["W", "w"] else "ground")))

const BODY_SAMPLE_OFFSETS: Array[Vector2] = [
	Vector2.ZERO,
	Vector2(10.0, 0.0),
	Vector2(-10.0, 0.0),
	Vector2(0.0, 6.0),
	Vector2(0.0, -6.0)
]

func _is_building_footprint_blocked(cell_f: Vector2) -> bool:
	for item in buildings:
		var rad: float = float(item.get("rad", 1.8))
		var half: float = 1.85 if rad >= 2.2 else (1.70 if rad >= 2.0 else 1.55)
		var bx: float = float(item.get("x", 0))
		var by: float = float(item.get("y", 0))
		if absf(cell_f.x - bx) < half and absf(cell_f.y - by) < half:
			return true
	return false

func is_walkable_tile(cell: Vector2i, traversal_mode: String = "ground") -> bool:
	# Three explicit collision categories: full wall; ordinary ground; low obstacle.
	# No mode can cross a map border, a house, a tall tree or sealed mountain X.
	var flag: String = tile_traversal_flag(cell)
	if flag == "solid":
		return false
	var airborne: bool = traversal_mode in ["sword", "wings"]
	if flag in ["shallow_water", "low_gap", "low_rock"] and not airborne:
		return false
	# Flight passes over houses/trees/decorations; only sealed terrain and
	# the map border block it (previously flight stuck on every roof/tree).
	if airborne:
		return true
	if _is_building_footprint_blocked(Vector2(float(cell.x), float(cell.y))):
		return false
	for item in decorations:
		var diff: Vector2 = Vector2(float(cell.x) - float(item.get("x", 0)), float(cell.y) - float(item.get("y", 0)))
		if diff.length_squared() < 0.65:
			return false
	for obstacle in traversal_obstacles:
		var diff: Vector2 = Vector2(float(cell.x) - float(obstacle.get("x", 0)), float(cell.y) - float(obstacle.get("y", 0)))
		if diff.length_squared() < 0.65:
			if not airborne or str(obstacle.get("traversal_flag", "low")) == "solid":
				return false
	return true

func is_walkable_world(where: Vector2, traversal_mode: String = "ground") -> bool:
	for offset in BODY_SAMPLE_OFFSETS:
		var pt: Vector2 = where + offset
		if not is_walkable_tile(world_tile(pt), traversal_mode):
			return false
		if _is_building_footprint_blocked(world_tile_f(pt)):
			return false
	return true

func can_traverse_segment(start: Vector2, finish: Vector2, mode: String) -> bool:
	# Escape hatch: if already standing somewhere unwalkable (edge spawn,
	# saved position), allow moving to a walkable finish instead of being
	# permanently stuck with vel=(0,0) in every direction.
	if not is_walkable_world(start, mode) and is_walkable_world(finish, mode):
		return true
	# Multiple samples prevent high-speed flight skipping a sealed wall/tile.
	var distance: float = start.distance_to(finish)
	var samples: int = maxi(1, ceili(distance / 9.0))
	for i in range(1, samples + 1):
		if not is_walkable_world(start.lerp(finish, float(i) / float(samples)), mode):
			return false
	return true

func _setup_navigation() -> void:
	navigation = AStarGrid2D.new()
	navigation.region = Rect2i(0, 0, map_width, map_height)
	navigation.cell_size = Vector2.ONE
	navigation.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	navigation.update()
	for y in range(map_height):
		for x in range(map_width):
			var pos: Vector2i = Vector2i(x, y)
			if not is_walkable_tile(pos):
				navigation.set_point_solid(pos, true)

func find_path(world_from: Vector2, world_to: Vector2) -> PackedVector2Array:
	var start: Vector2i = world_tile(world_from)
	var finish: Vector2i = world_tile(world_to)
	var out: PackedVector2Array = PackedVector2Array()
	if not navigation.is_in_boundsv(start) or not navigation.is_in_boundsv(finish):
		return out
	if navigation.is_point_solid(start) or navigation.is_point_solid(finish):
		return out
	var cells: Array[Vector2i] = navigation.get_id_path(start, finish)
	for i in range(1, cells.size()):
		out.append(tile_world(cells[i]))
	return out

func spawn_point(entry: String = "start") -> Vector2:
	var info: Dictionary = map_data.get("spawns", {})
	var pair: Array = info.get(entry, info.get("start", [5, 5]))
	return tile_world(Vector2i(int(pair[0]), int(pair[1])))

func exit_for(edge: String) -> Dictionary:
	return map_data.get("exits", {}).get(edge, {})

func update_visible_chunks(player_world: Vector2, viewport_size: Vector2, zoom: Vector2, delta: float) -> void:
	culled_timer -= delta
	if culled_timer > 0.0:
		return
	culled_timer = 0.2
	var half: Vector2 = viewport_size / zoom * 0.55
	var visible_rect: Rect2 = Rect2(player_world - half, half * 2.0)
	for chunk in chunks:
		chunk.visible = visible_rect.intersects(chunk.bounds)
