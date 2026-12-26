extends Node2D
class_name TileChunk021

var world_area
var from_cell: Vector2i = Vector2i.ZERO
var size_cells: Vector2i = Vector2i(12, 12)
var bounds: Rect2 = Rect2()
var terrain_bake: Texture2D = null
var biome_map: String = ""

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
	biome_map = str(world_area.map_id)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()

func _draw() -> void:
	if world_area == null:
		return
	if terrain_bake != null:
		# Same pixel centers and collision data, no individually tiled dark diamond edges.
		draw_texture_rect(terrain_bake, world_area.terrain_chunk_draw_rect(from_cell, size_cells), false)
		_draw_environment_details()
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
	_draw_environment_details()

func _cell_hash(x: int, y: int) -> int:
	var h: int = absi((x * 73856093) ^ (y * 19349663) ^ ((x + y * 31) * 83492791)) & 0x3fffffff
	return ((h ^ (h >> 11)) * 1664525 + 1013904223) & 0x3fffffff

func _draw_environment_details() -> void:
	for y in range(from_cell.y, from_cell.y + size_cells.y):
		for x in range(from_cell.x, from_cell.x + size_cells.x):
			var cell: Vector2i = Vector2i(x, y)
			var kind: String = world_area.terrain_kind(cell)
			var center: Vector2 = world_area.tile_world(cell)
			var h: int = _cell_hash(x, y)
			var h2: int = _cell_hash(x + 97, y - 53)
			match kind:
				"water":
					_draw_water_detail(center, h, h2)
				"grass", "forest":
					_draw_foliage_detail(center, kind, h, h2)
				"road":
					_draw_road_detail(center, h, h2)
				"mountain":
					_draw_mountain_detail(center, h, h2)
				"dirt":
					_draw_dirt_detail(center, h, h2)

# Ground detail is procedural and visual-only. Strokes are >=2px and accent
# clusters span >=20px so they read at the 1280x720, zoom-1 gameplay camera
# on 84x48 iso tiles. Each map gets its own biome accent via biome_map.

func _draw_water_detail(center: Vector2, h: int, h2: int) -> void:
	var ox: float = float((h % 21) - 10)
	var oy: float = float(((h >> 4) % 11) - 5)
	# Qing Mao stream ripples: jade swell + crisp current + foam glints.
	if (h % 2) == 0:
		draw_line(center + Vector2(ox - 13.0, oy - 3.0), center + Vector2(ox + 11.0, oy - 3.0), Color(0.42, 0.82, 0.80, 0.30), 2.6)
		draw_line(center + Vector2(ox - 10.0, oy), center + Vector2(ox + 10.0, oy), Color(0.70, 0.94, 0.93, 0.40), 2.2)
	if (h2 % 3) == 0:
		draw_line(center + Vector2(-ox - 8.0, oy + 5.0), center + Vector2(-ox + 7.0, oy + 5.0), Color(0.78, 0.96, 0.97, 0.28), 2.0)
	if (h2 % 2) == 0:
		var fx: float = float((h2 % 19) - 9)
		var fy: float = float(((h2 >> 5) % 9) - 4)
		draw_rect(Rect2(center + Vector2(fx, fy), Vector2(5.0, 2.0)), Color(0.94, 0.99, 0.99, 0.45))
		if (h2 % 4) == 0:
			draw_rect(Rect2(center + Vector2(fx + 7.0, fy + 3.0), Vector2(4.0, 2.0)), Color(0.92, 0.99, 0.99, 0.36))
	if biome_map == "ngoai_trai" and (h % 3) == 0:
		# Bamboo leaves drifting on Suoi Thanh Truc.
		var lx: float = float((h2 % 17) - 8)
		var ly: float = float(((h >> 6) % 9) - 4)
		draw_line(center + Vector2(lx - 8.0, ly + 2.0), center + Vector2(lx + 2.0, ly), Color(0.38, 0.66, 0.34, 0.55), 2.4)
		draw_line(center + Vector2(lx + 4.0, ly + 4.0), center + Vector2(lx + 13.0, ly + 2.0), Color(0.50, 0.76, 0.40, 0.48), 2.2)

func _draw_foliage_detail(center: Vector2, kind: String, h: int, h2: int) -> void:
	var is_forest: bool = kind == "forest"
	if (h % 3) != 0:
		var gx: float = float((h % 29) - 14)
		var gy: float = float(((h >> 5) % 13) - 6)
		var blade_a: Color = Color(0.24, 0.52, 0.30, 0.55) if is_forest else Color(0.42, 0.70, 0.34, 0.52)
		var blade_b: Color = Color(0.36, 0.62, 0.36, 0.46) if is_forest else Color(0.58, 0.80, 0.42, 0.44)
		draw_line(center + Vector2(gx, gy), center + Vector2(gx - 3.5, gy - 8.0), blade_a, 2.0)
		draw_line(center + Vector2(gx + 2.0, gy), center + Vector2(gx + 5.5, gy - 7.0), blade_a, 2.0)
		if (h >> 9) % 2 == 0:
			draw_line(center + Vector2(gx + 1.0, gy + 0.5), center + Vector2(gx + 1.5, gy - 9.0), blade_b, 2.0)
	if (is_forest and (h2 % 3) == 0) or (not is_forest and (h2 % 6) == 0):
		var lx: float = float((h2 % 27) - 13)
		var ly: float = float(((h2 >> 4) % 13) - 6)
		var leaf_col: Color = Color(0.30, 0.58, 0.28, 0.60) if is_forest else Color(0.46, 0.72, 0.32, 0.52)
		draw_line(center + Vector2(lx, ly), center + Vector2(lx + 6.0, ly - 2.0), leaf_col, 2.2)
		draw_line(center + Vector2(lx + 8.0, ly + 3.0), center + Vector2(lx + 13.0, ly + 1.0), Color(leaf_col.r, leaf_col.g, leaf_col.b, 0.46), 2.0)
	var flower_mod: int = 17 if is_forest else 11
	if (h % flower_mod) == 0:
		var bx: float = float(((h >> 7) % 23) - 11)
		var by: float = float(((h2 >> 6) % 11) - 5)
		var petal_col: Color = Color(0.96, 0.86, 0.50, 0.80) if (h2 % 2) == 0 else Color(0.97, 0.95, 0.85, 0.78)
		draw_rect(Rect2(center + Vector2(bx, by), Vector2(3.0, 3.0)), petal_col)
		draw_rect(Rect2(center + Vector2(bx + 4.0, by - 2.0), Vector2(3.0, 3.0)), Color(petal_col.r, petal_col.g, petal_col.b, 0.62))
		draw_rect(Rect2(center + Vector2(bx + 2.0, by + 4.0), Vector2(2.0, 2.0)), Color(0.24, 0.46, 0.26, 0.62))
	match biome_map:
		"co_nguyet_trai":
			if not is_forest and (h2 % 9) == 0:
				# Moon-petal drift across the clan lawns, spanning ~26px.
				var px: float = float((h % 15) - 7)
				var py: float = float(((h >> 8) % 9) - 4)
				for i in range(5):
					var off: Vector2 = Vector2(px + float(i) * 6.0 - 12.0, py + float((i * 7) % 5) - 2.0)
					draw_rect(Rect2(center + off, Vector2(4.0, 3.0)), Color(0.97, 0.93, 0.88, 0.72))
		"ngoai_trai":
			if is_forest and (h % 9) == 0:
				# Bamboo shoots pushing through the forest floor.
				var sx: float = float((h2 % 19) - 9)
				var sy: float = float(((h >> 5) % 9) - 2)
				for i in range(3):
					var bx2: float = sx + float(i) * 7.0 - 7.0
					var shoot: PackedVector2Array = PackedVector2Array([
						center + Vector2(bx2 - 3.0, sy), center + Vector2(bx2, sy - 10.0 - float(i % 2) * 3.0),
						center + Vector2(bx2 + 3.0, sy)
					])
					draw_colored_polygon(shoot, Color(0.36, 0.58, 0.30, 0.58))
					draw_line(center + Vector2(bx2 - 2.5, sy - 5.0), center + Vector2(bx2 + 2.5, sy - 5.0), Color(0.82, 0.90, 0.62, 0.50), 2.0)
		"nui_thanh_mao":
			if is_forest and (h2 % 4) == 0:
				# Cold moss mats clinging to the high forest floor.
				var mx: float = float((h % 17) - 8)
				var my: float = float(((h >> 6) % 9) - 4)
				draw_rect(Rect2(center + Vector2(mx - 10.0, my), Vector2(12.0, 4.0)), Color(0.34, 0.52, 0.34, 0.50))
				draw_rect(Rect2(center + Vector2(mx + 1.0, my + 3.0), Vector2(10.0, 4.0)), Color(0.42, 0.60, 0.38, 0.42))

func _draw_road_detail(center: Vector2, h: int, h2: int) -> void:
	if (h % 3) == 0:
		# Moss tufts near one of the four isometric diamond flagstone borders.
		var quadrant: int = h & 3
		var sx: float = -1.0 if (quadrant & 1) == 0 else 1.0
		var sy: float = -1.0 if (quadrant & 2) == 0 else 1.0
		var t: float = 0.25 + float((h >> 3) % 5) * 0.12
		var mx: float = sx * lerpf(4.0, 24.0, t)
		var my: float = sy * lerpf(15.0, 5.0, t)
		draw_rect(Rect2(center + Vector2(mx, my), Vector2(4.0, 2.0)), Color(0.32, 0.54, 0.30, 0.60))
		draw_line(center + Vector2(mx + 1.0, my), center + Vector2(mx - 2.0, my - 5.0), Color(0.46, 0.66, 0.38, 0.55), 2.0)
		draw_line(center + Vector2(mx + 3.0, my), center + Vector2(mx + 6.0, my - 4.0), Color(0.32, 0.54, 0.30, 0.55), 2.0)
	if (h2 % 4) == 0:
		var cx: float = float((h2 % 21) - 10)
		var cy: float = float(((h2 >> 5) % 9) - 4)
		draw_line(center + Vector2(cx - 6.0, cy + 2.0), center + Vector2(cx + 5.0, cy - 2.0), Color(0.24, 0.26, 0.24, 0.28), 2.0)
	match biome_map:
		"co_nguyet_trai":
			if (h % 4) == 0:
				# Sunlit flagstone edges along the clan's swept avenues.
				draw_line(center + Vector2(-30.0, -7.0), center + Vector2(-8.0, -19.0), Color(0.92, 0.90, 0.80, 0.20), 2.4)
				draw_line(center + Vector2(8.0, 19.0), center + Vector2(30.0, 7.0), Color(0.30, 0.30, 0.28, 0.18), 2.4)
		"duoi_chan_nui":
			if (h % 3) == 0:
				# Twin cart-wheel ruts worn into the market road, ~34px long.
				var ry: float = float((h2 % 7) - 3)
				draw_line(center + Vector2(-17.0, ry + 8.0), center + Vector2(17.0, ry - 8.0), Color(0.36, 0.30, 0.22, 0.34), 2.6)
				draw_line(center + Vector2(-17.0, ry + 13.0), center + Vector2(17.0, ry - 3.0), Color(0.36, 0.30, 0.22, 0.28), 2.6)
			if (h2 % 5) == 0:
				# Golden market dust settled between the stones.
				var dx: float = float((h % 19) - 9)
				var dy: float = float(((h >> 6) % 9) - 4)
				draw_rect(Rect2(center + Vector2(dx - 7.0, dy), Vector2(14.0, 4.0)), Color(0.86, 0.70, 0.44, 0.30))

func _draw_mountain_detail(center: Vector2, h: int, h2: int) -> void:
	if (h % 2) == 0:
		var rx: float = float((h % 21) - 10)
		var ry: float = float(((h >> 4) % 9) - 4)
		var span: float = 8.0 + float(h2 % 5)
		draw_line(center + Vector2(rx - span, ry + 2.0), center + Vector2(rx + span, ry - 3.0), Color(0.80, 0.84, 0.86, 0.30), 2.2)
		draw_line(center + Vector2(rx - span + 1.0, ry + 5.0), center + Vector2(rx + span - 1.0, ry), Color(0.18, 0.21, 0.24, 0.36), 2.2)
	if (h2 % 5) == 0:
		var lx: float = float((h2 % 17) - 8)
		var ly: float = float(((h2 >> 5) % 9) - 4)
		draw_rect(Rect2(center + Vector2(lx, ly), Vector2(4.0, 2.0)), Color(0.36, 0.52, 0.34, 0.48))
	if biome_map == "nui_thanh_mao" and (h % 11) == 0:
		# Primeval-essence ore vein glinting through the rock, ~26px long.
		var vx: float = float((h2 % 13) - 6)
		var vy: float = float(((h >> 7) % 9) - 4)
		draw_line(center + Vector2(vx - 13.0, vy + 4.0), center + Vector2(vx + 13.0, vy - 4.0), Color(0.55, 0.92, 0.78, 0.48), 2.6)
		draw_line(center + Vector2(vx - 4.0, vy + 6.0), center + Vector2(vx + 6.0, vy + 1.0), Color(0.78, 0.98, 0.88, 0.42), 2.0)
		draw_rect(Rect2(center + Vector2(vx - 2.0, vy - 3.0), Vector2(4.0, 3.0)), Color(0.88, 1.0, 0.94, 0.68))

func _draw_dirt_detail(center: Vector2, h: int, h2: int) -> void:
	if (h % 2) == 0:
		var px: float = float((h % 23) - 11)
		var py: float = float(((h >> 5) % 11) - 5)
		draw_rect(Rect2(center + Vector2(px, py), Vector2(4.0, 2.0)), Color(0.42, 0.33, 0.22, 0.50))
		draw_rect(Rect2(center + Vector2(px + 8.0, py + 3.0), Vector2(3.0, 2.0)), Color(0.78, 0.68, 0.52, 0.45))
	match biome_map:
		"co_nguyet_trai":
			if (h2 % 3) == 0:
				# Broom-swept arcs in the clan courtyards.
				var ax: float = float((h % 13) - 6)
				var ay: float = float(((h >> 6) % 9) - 4)
				draw_line(center + Vector2(ax - 13.0, ay + 4.0), center + Vector2(ax + 2.0, ay - 3.0), Color(0.84, 0.74, 0.56, 0.45), 2.2)
				draw_line(center + Vector2(ax - 9.0, ay + 7.0), center + Vector2(ax + 6.0, ay), Color(0.84, 0.74, 0.56, 0.36), 2.2)
		"duoi_chan_nui":
			if (h2 % 3) == 0:
				# Straw scattered around the market stalls.
				var sx: float = float((h % 17) - 8)
				var sy: float = float(((h >> 6) % 9) - 4)
				draw_line(center + Vector2(sx - 10.0, sy + 2.0), center + Vector2(sx + 4.0, sy - 2.0), Color(0.88, 0.72, 0.38, 0.68), 2.2)
				draw_line(center + Vector2(sx - 4.0, sy + 5.0), center + Vector2(sx + 11.0, sy + 1.0), Color(0.80, 0.64, 0.32, 0.58), 2.2)
		"nui_thanh_mao":
			if (h2 % 3) == 0:
				# Pale scree gravel spilled across the mountain trail.
				var gx: float = float((h % 19) - 9)
				var gy: float = float(((h >> 6) % 9) - 4)
				draw_rect(Rect2(center + Vector2(gx - 9.0, gy), Vector2(5.0, 3.0)), Color(0.86, 0.88, 0.90, 0.60))
				draw_rect(Rect2(center + Vector2(gx + 1.0, gy + 3.0), Vector2(4.0, 3.0)), Color(0.74, 0.78, 0.82, 0.55))
				draw_rect(Rect2(center + Vector2(gx + 8.0, gy - 2.0), Vector2(4.0, 2.0)), Color(0.90, 0.92, 0.94, 0.50))
		"ngoai_trai":
			if (h2 % 4) == 0:
				# Damp leaf litter near the stream banks.
				var lx: float = float((h % 17) - 8)
				var ly: float = float(((h >> 6) % 9) - 4)
				draw_line(center + Vector2(lx - 9.0, ly + 2.0), center + Vector2(lx + 3.0, ly - 2.0), Color(0.40, 0.58, 0.30, 0.62), 2.4)
				draw_line(center + Vector2(lx - 2.0, ly + 5.0), center + Vector2(lx + 10.0, ly + 1.0), Color(0.52, 0.68, 0.36, 0.52), 2.2)
