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
	terrain_bake = load(bake_path) if FileAccess.file_exists(bake_path) else null
	# Smooth pre-rendered terrain: linear upscale, no pixel steps.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
					_draw_road_detail(cell, center, h, h2)
				"dirt":
					_draw_dirt_detail(center, h, h2)
				"mountain":
					_draw_mountain_detail(center, h, h2)

func _draw_water_detail(center: Vector2, h: int, h2: int) -> void:
	var ox: float = float((h % 21) - 10)
	var oy: float = float(((h >> 4) % 11) - 5)
	# Multi-layered Qing Mao mountain stream ripples: soft jade-cyan swell + crisp current + foam glints.
	var swell_col: Color = Color(0.42, 0.80, 0.78, 0.28)
	var ripple_col: Color = Color(0.68, 0.93, 0.92, 0.38)
	var foam_col: Color = Color(0.93, 0.99, 0.99, 0.44)
	draw_line(center + Vector2(ox - 11.0, oy - 2.0), center + Vector2(ox + 9.0, oy - 2.0), swell_col, 2.0)
	draw_line(center + Vector2(ox - 8.0, oy), center + Vector2(ox + 8.0, oy), ripple_col, 1.4)
	draw_line(center + Vector2(-ox - 6.0, oy + 4.0), center + Vector2(-ox + 5.0, oy + 4.0), Color(0.76, 0.95, 0.96, 0.26), 1.2)
	if (h2 % 2) == 0:
		var fx: float = float((h2 % 19) - 9)
		var fy: float = float(((h2 >> 5) % 9) - 4)
		draw_rect(Rect2(center + Vector2(fx, fy), Vector2(3.0, 1.0)), foam_col)
		if (h2 % 4) == 0:
			draw_rect(Rect2(center + Vector2(fx + 5.0, fy + 2.0), Vector2(2.0, 1.0)), Color(0.90, 0.99, 0.99, 0.32))
	# Lily pads with an occasional pale bloom (pond identity, stage 4).
	if (h % 7) == 0:
		var lx: float = float((h2 % 25) - 12)
		var ly: float = float(((h2 >> 6) % 11) - 5)
		var pad: PackedVector2Array = PackedVector2Array()
		for i in range(10):
			var a: float = float(i) * TAU / 10.0
			pad.append(center + Vector2(lx + cos(a) * 6.5, ly + sin(a) * 3.2))
		draw_colored_polygon(pad, Color(0.24, 0.52, 0.34, 0.55))
		draw_line(center + Vector2(lx, ly), center + Vector2(lx + 5.0, ly - 1.5), Color(0.16, 0.38, 0.26, 0.55), 1.0)
		if (h2 % 3) == 0:
			draw_rect(Rect2(center + Vector2(lx - 1.0, ly - 3.0), Vector2(3.0, 2.0)), Color(0.96, 0.88, 0.94, 0.75))
	# Long moonlight glint streaks drifting across open water.
	if (h2 % 9) == 0:
		var mx: float = float((h % 17) - 8)
		var my: float = float(((h >> 7) % 9) - 4)
		draw_line(center + Vector2(mx - 13.0, my), center + Vector2(mx + 13.0, my), Color(0.88, 0.96, 1.0, 0.30), 1.6)
		draw_line(center + Vector2(mx - 8.0, my + 3.0), center + Vector2(mx + 8.0, my + 3.0), Color(0.88, 0.96, 1.0, 0.18), 1.2)

func _soft_ellipse(at: Vector2, rx: float, ry: float, col: Color) -> void:
	# Layered translucent ellipses fake a soft gradient pool of light/shade.
	for layer in range(3):
		var t: float = 1.0 - float(layer) * 0.28
		var pts: PackedVector2Array = PackedVector2Array()
		for i in range(16):
			var a: float = float(i) * TAU / 16.0
			pts.append(at + Vector2(cos(a) * rx * t, sin(a) * ry * t))
		draw_colored_polygon(pts, Color(col.r, col.g, col.b, col.a * (0.45 + float(layer) * 0.28)))

func _draw_foliage_detail(center: Vector2, kind: String, h: int, h2: int) -> void:
	var is_forest: bool = kind == "forest"
	if (h2 % 5) == 0:
		# Soft canopy shade patch so clearings read as lit pools of ground.
		var sx: float = float((h % 21) - 10)
		var sy: float = float(((h >> 6) % 9) - 4)
		_soft_ellipse(center + Vector2(sx, sy), 19.0, 9.0,
			Color(0.05, 0.12, 0.07, 0.13 if is_forest else 0.08))
	if (h % 7) == 0:
		# Warm sunlit pool between shade patches: layered light, not flat fill.
		var lx2: float = float((h2 % 25) - 12)
		var ly2: float = float(((h >> 8) % 11) - 5)
		_soft_ellipse(center + Vector2(lx2, ly2), 15.0, 7.0, Color(0.98, 0.90, 0.58, 0.07))
	if (h % 3) != 0:
		var gx: float = float((h % 29) - 14)
		var gy: float = float(((h >> 5) % 13) - 6)
		var blade_a: Color = Color(0.26, 0.50, 0.32, 0.38) if is_forest else Color(0.44, 0.66, 0.36, 0.36)
		var blade_b: Color = Color(0.35, 0.58, 0.38, 0.30) if is_forest else Color(0.54, 0.74, 0.42, 0.28)
		draw_line(center + Vector2(gx, gy), center + Vector2(gx - 2.5, gy - 5.0), blade_a, 1.2)
		draw_line(center + Vector2(gx + 1.5, gy), center + Vector2(gx + 4.0, gy - 4.5), blade_a, 1.2)
		if (h >> 9) % 2 == 0:
			draw_line(center + Vector2(gx + 0.5, gy + 0.5), center + Vector2(gx + 1.0, gy - 6.0), blade_b, 1.0)
	if (h2 % 2) == 0:
		var tx2: float = float((h2 % 31) - 15)
		var ty2: float = float(((h2 >> 7) % 13) - 6)
		var tuft: Color = Color(0.30, 0.54, 0.34, 0.34) if is_forest else Color(0.50, 0.70, 0.38, 0.32)
		for blade in range(4):
			var lean: float = -3.0 + float(blade) * 2.0
			draw_line(center + Vector2(tx2 + float(blade) * 1.4, ty2),
				center + Vector2(tx2 + float(blade) * 1.4 + lean, ty2 - 5.5 - float(blade % 2) * 1.5), tuft, 1.1)
	if (is_forest and (h2 % 3) == 0) or (not is_forest and (h2 % 6) == 0):
		var lx: float = float((h2 % 27) - 13)
		var ly: float = float(((h2 >> 4) % 13) - 6)
		var leaf_col: Color = Color(0.32, 0.56, 0.30, 0.44) if is_forest else Color(0.48, 0.68, 0.34, 0.36)
		draw_line(center + Vector2(lx, ly), center + Vector2(lx + 3.0, ly - 1.2), leaf_col, 1.2)
		draw_line(center + Vector2(lx + 4.5, ly + 1.5), center + Vector2(lx + 7.0, ly + 0.5), Color(leaf_col.r, leaf_col.g, leaf_col.b, 0.30), 1.0)
	var flower_mod: int = 17 if is_forest else 11
	if (h % flower_mod) == 0:
		var bx: float = float(((h >> 7) % 23) - 11)
		var by: float = float(((h2 >> 6) % 11) - 5)
		var petal_col: Color = Color(0.94, 0.85, 0.52, 0.58) if (h2 % 2) == 0 else Color(0.95, 0.94, 0.84, 0.55)
		draw_circle(center + Vector2(bx, by), 1.9, petal_col)
		draw_circle(center + Vector2(bx + 2.6, by - 1.2), 1.5, Color(petal_col.r, petal_col.g, petal_col.b, 0.44))
		draw_circle(center + Vector2(bx + 1.0, by + 2.2), 1.0, Color(0.25, 0.45, 0.27, 0.46))

func _draw_dirt_detail(center: Vector2, h: int, h2: int) -> void:
	if (h % 3) == 0:
		var px: float = float((h % 27) - 13)
		var py: float = float(((h >> 5) % 11) - 5)
		draw_rect(Rect2(center + Vector2(px, py), Vector2(3.0, 2.0)), Color(0.62, 0.58, 0.50, 0.40))
		draw_rect(Rect2(center + Vector2(px + 5.0, py + 2.0), Vector2(2.0, 1.0)), Color(0.50, 0.46, 0.40, 0.36))
	if (h2 % 4) == 0:
		var tx: float = float((h2 % 25) - 12)
		var ty: float = float(((h2 >> 4) % 11) - 5)
		draw_line(center + Vector2(tx, ty), center + Vector2(tx - 2.0, ty - 4.5), Color(0.44, 0.60, 0.34, 0.40), 1.1)
		draw_line(center + Vector2(tx + 2.0, ty), center + Vector2(tx + 4.0, ty - 4.0), Color(0.44, 0.60, 0.34, 0.34), 1.1)

func _draw_road_detail(cell: Vector2i, center: Vector2, h: int, h2: int) -> void:
	# Stone causeway: pale edge stones + a wet reflection line beside water.
	for offset in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		if world_area.terrain_kind(cell + offset) == "water":
			var side: float = -1.0 if offset.y < 0 or offset.x < 0 else 1.0
			var along_x: bool = offset.y != 0
			var edge_a: Vector2 = center + (Vector2(-26.0, side * 13.0) if along_x else Vector2(side * 26.0, -13.0))
			var edge_b: Vector2 = center + (Vector2(26.0, side * 13.0) if along_x else Vector2(side * 26.0, 13.0))
			draw_line(edge_a, edge_b, Color(0.78, 0.80, 0.74, 0.50), 2.2)
			draw_line(edge_a + Vector2(0, 2.5), edge_b + Vector2(0, 2.5), Color(0.30, 0.34, 0.34, 0.35), 1.4)
			break
	if (h % 3) == 0:
		# Place moss tufts near one of the four isometric diamond flagstone borders.
		var quadrant: int = h & 3
		var sx: float = -1.0 if (quadrant & 1) == 0 else 1.0
		var sy: float = -1.0 if (quadrant & 2) == 0 else 1.0
		var t: float = 0.25 + float((h >> 3) % 5) * 0.12
		var mx: float = sx * lerpf(4.0, 24.0, t)
		var my: float = sy * lerpf(15.0, 5.0, t)
		var moss_dark: Color = Color(0.34, 0.52, 0.32, 0.42)
		var moss_light: Color = Color(0.46, 0.62, 0.40, 0.32)
		draw_rect(Rect2(center + Vector2(mx, my), Vector2(2.0, 1.0)), moss_dark)
		draw_line(center + Vector2(mx + 1.0, my), center + Vector2(mx - 1.0, my - 3.0), moss_light, 1.0)
		draw_line(center + Vector2(mx + 2.0, my), center + Vector2(mx + 3.5, my - 2.5), moss_dark, 1.0)
	if (h2 % 4) == 0:
		var cx: float = float((h2 % 21) - 10)
		var cy: float = float(((h2 >> 5) % 9) - 4)
		draw_line(center + Vector2(cx - 3.0, cy + 1.0), center + Vector2(cx + 2.0, cy - 1.0), Color(0.26, 0.28, 0.26, 0.24), 1.0)

func _draw_mountain_detail(center: Vector2, h: int, h2: int) -> void:
	if (h % 2) == 0:
		var rx: float = float((h % 21) - 10)
		var ry: float = float(((h >> 4) % 9) - 4)
		var span: float = 5.0 + float(h2 % 4)
		draw_line(center + Vector2(rx - span, ry + 1.5), center + Vector2(rx + span, ry - 2.5), Color(0.76, 0.80, 0.82, 0.26), 1.2)
		draw_line(center + Vector2(rx - span + 1.0, ry + 3.0), center + Vector2(rx + span - 1.0, ry - 1.0), Color(0.20, 0.23, 0.26, 0.32), 1.2)
	if (h2 % 5) == 0:
		var lx: float = float((h2 % 17) - 8)
		var ly: float = float(((h2 >> 5) % 9) - 4)
		draw_rect(Rect2(center + Vector2(lx, ly), Vector2(2.0, 1.0)), Color(0.36, 0.50, 0.36, 0.30))
