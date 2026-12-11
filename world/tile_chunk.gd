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
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()

func _draw() -> void:
	if world_area == null:
		return
	if terrain_bake != null:
		# Same pixel centers and collision data, no individually tiled dark diamond edges.
		draw_texture_rect(terrain_bake, world_area.terrain_chunk_draw_rect(from_cell, size_cells), false)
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
