extends Node2D
class_name TileChunk021

var world_area
var from_cell: Vector2i = Vector2i.ZERO
var size_cells: Vector2i = Vector2i(12, 12)
var bounds: Rect2 = Rect2()
var terrain_bake: Texture2D = null

func configure(master: Node, origin: Vector2i, dimensions: Vector2i) -> void:
	world_area = master
	from_cell = origin
	size_cells = dimensions
	var corners: Array[Vector2] = [
		world_area.tile_world(origin),
		world_area.tile_world(origin + Vector2i(dimensions.x, 0)),
		world_area.tile_world(origin + Vector2i(0, dimensions.y)),
		world_area.tile_world(origin + dimensions)
	]
	var minp: Vector2 = corners[0]
	var maxp: Vector2 = corners[0]
	for corner in corners:
		minp = Vector2(minf(minp.x, corner.x), minf(minp.y, corner.y))
		maxp = Vector2(maxf(maxp.x, corner.x), maxf(maxp.y, corner.y))
	bounds = Rect2(minp - Vector2(100, 80), maxp - minp + Vector2(200, 160))
	# Baked texture is visual-only. Fallback to v0.24.1 tiles if asset missing.
	var bake_path: String = world_area.terrain_chunk_asset(origin)
	terrain_bake = load(bake_path) if ResourceLoader.exists(bake_path) else null
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	queue_redraw()

func _draw() -> void:
	if world_area == null:
		return
	if terrain_bake != null:
		# Same pixel centers and collision data, no individually tiled dark diamond edges.
		draw_texture_rect(terrain_bake, world_area.terrain_chunk_draw_rect(from_cell, size_cells), false)
		_draw_water_accents()
		return
	for y in range(from_cell.y, from_cell.y + size_cells.y):
		for x in range(from_cell.x, from_cell.x + size_cells.x):
			var tex: Texture2D = world_area.tile_texture(Vector2i(x, y))
			if tex == null:
				continue
			var cell: Vector2i = Vector2i(x, y)
			var center: Vector2 = world_area.tile_world(cell)
			# Fill microscopic diamond seams using the tile's own base color.
			# Unlike the old outlined tiles this does not draw a dark grid.
			var corners: PackedVector2Array = PackedVector2Array([
				center + Vector2(0, -24), center + Vector2(42, 0),
				center + Vector2(0, 24), center + Vector2(-42, 0)
			])
			draw_colored_polygon(corners, world_area.terrain_fill_color(cell))
			draw_texture(tex, center - Vector2(42, 24))
	_draw_water_accents()

func _draw_water_accents() -> void:
	for y in range(from_cell.y, from_cell.y + size_cells.y):
		for x in range(from_cell.x, from_cell.x + size_cells.x):
			var cell: Vector2i = Vector2i(x, y)
			var kind: String = world_area.terrain_kind(cell)
			var center: Vector2 = world_area.tile_world(cell)
			var h: int = absi(x * 73856093 ^ y * 19349663)
			if kind == "water":
				var ox: float = float((h % 21) - 10)
				var oy: float = float(((h >> 4) % 11) - 5)
				draw_line(center + Vector2(ox - 9.0, oy), center + Vector2(ox + 9.0, oy), Color(0.78, 0.94, 0.99, 0.38), 1.6)
				draw_line(center + Vector2(-ox - 5.0, oy + 4.0), center + Vector2(-ox + 5.0, oy + 4.0), Color(0.86, 0.97, 1.0, 0.22), 1.2)
			elif kind in ["grass", "forest"] and (h % 5) == 0:
				var gx: float = float((h % 31) - 15)
				var gy: float = float(((h >> 5) % 15) - 7)
				var tuft_col: Color = Color(0.42, 0.62, 0.36, 0.30) if kind == "grass" else Color(0.28, 0.50, 0.32, 0.30)
				draw_line(center + Vector2(gx, gy), center + Vector2(gx - 2.5, gy - 5.0), tuft_col, 1.2)
				draw_line(center + Vector2(gx + 1.5, gy), center + Vector2(gx + 4.0, gy - 4.5), tuft_col, 1.2)
