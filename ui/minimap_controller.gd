extends Control
class_name MiniMapController0212

const WIDTH: float = 206.0
const HEIGHT: float = 145.0
const MAP_INSET: float = 11.0

var game: Node
var backing: ImageTexture
var previous_area: String = ""
var landmarks: Array = []
var named_npcs: Array = []
var exit_edges: Array = []
var redraw_clock: float = 0.0

func setup(main: Node) -> void:
	game = main
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	size = Vector2(WIDTH, HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tooltip_text = "Bản đồ khu vực · Ngọc: vị trí · Vàng: công trình · Lam: NPC trọng điểm · Trắng: lối sang khu vực khác"
	refresh_area()

func refresh_area() -> void:
	if game == null or game.area == null:
		return
	var world: AreaView021 = game.area
	previous_area = world.map_id
	var width: int = world.map_width
	var height: int = world.map_height
	var img: Image = Image.create(width, height, false, Image.FORMAT_RGBA8)
	for y in range(height):
		for x in range(width):
			var tile_id: String = world.tile_char(Vector2i(x, y))
			var color: Color = Color("2c5443")
			if tile_id in ["W", "w"]:
				color = Color("2e6b7d")
			elif tile_id == "X":
				color = Color("5d665c")
			elif tile_id in ["R", "r", "P", "p"]:
				color = Color("9a8a5f")
			elif tile_id in ["D", "d"]:
				color = Color("776a4b")
			# Deterministic painterly variation so the map is not flat blocks.
			var grain: float = 0.92 + 0.16 * fposmod(sin(float(x * 37 + y * 91)) * 43758.5, 1.0)
			img.set_pixel(x, y, Color(color.r * grain, color.g * grain, color.b * grain))
	backing = ImageTexture.create_from_image(img)
	landmarks.clear()
	named_npcs.clear()
	exit_edges = world.map_data.get("exits", {}).keys()
	var objects: Dictionary = world.map_data.get("objects", {})
	for item in objects.get("buildings", []):
		if str(item.get("label", "")) != "" and str(item.get("interact", "")) != "":
			landmarks.append(item)
	for npc in objects.get("npcs", []):
		if str(npc.get("special", "")) != "":
			named_npcs.append(npc)
	queue_redraw()

func _process(delta: float) -> void:
	if game == null or game.area == null:
		return
	if previous_area != game.area.map_id:
		refresh_area()
	redraw_clock -= delta
	if redraw_clock <= 0.0:
		redraw_clock = 0.12
		queue_redraw()

func _point_for_cell(cell: Vector2i) -> Vector2:
	var usable_w: float = size.x - MAP_INSET * 2.0
	var usable_h: float = size.y - MAP_INSET * 2.0
	return Vector2(MAP_INSET + (float(cell.x) + 0.5) / maxf(float(game.area.map_width), 1.0) * usable_w,
		MAP_INSET + (float(cell.y) + 0.5) / maxf(float(game.area.map_height), 1.0) * usable_h)

func _draw() -> void:
	# Ornate jade/gold frame matching the HUD panels, crescent corners.
	draw_rect(Rect2(Vector2(3, 4), size - Vector2(6, 4)), Color(0, 0, 0, 0.38), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.11, 0.11, 0.96), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color("d8be82"), false, 2.0)
	draw_rect(Rect2(Vector2(4, 4), size - Vector2(8, 8)), Color(0.45, 0.38, 0.22, 0.9), false, 1.0)
	for corner in [Vector2(9, 9), Vector2(size.x - 9, 9), Vector2(9, size.y - 9), Vector2(size.x - 9, size.y - 9)]:
		draw_circle(corner, 4.6, Color("f0d696"))
		draw_circle(corner + Vector2(2.2, -0.6), 3.9, Color(0.03, 0.11, 0.11, 1.0))
		draw_circle(corner, 1.5, Color("60e0be"))
	if game == null or game.area == null or backing == null:
		return
	var rect: Rect2 = Rect2(Vector2(MAP_INSET, MAP_INSET), size - Vector2.ONE * MAP_INSET * 2.0)
	draw_texture_rect(backing, rect, false)
	# Area exits: pale ring markers on the map edge they leave through.
	for edge in exit_edges:
		var marker: Vector2 = rect.position + rect.size * 0.5
		match str(edge):
			"west":
				marker.x = rect.position.x + 4.0
			"east":
				marker.x = rect.position.x + rect.size.x - 4.0
			"north":
				marker.y = rect.position.y + 4.0
			"south":
				marker.y = rect.position.y + rect.size.y - 4.0
		draw_circle(marker, 4.6, Color(0.05, 0.12, 0.14, 0.9))
		draw_arc(marker, 4.0, 0.0, TAU, 20, Color("f2ecd8"), 1.6)
		draw_circle(marker, 1.6, Color("f2ecd8"))
	for building in landmarks:
		var cell: Vector2i = Vector2i(int(building.get("x", 0)), int(building.get("y", 0)))
		var center: Vector2 = _point_for_cell(cell)
		var diamond: PackedVector2Array = PackedVector2Array([center + Vector2(0, -4.2), center + Vector2(4.2, 0), center + Vector2(0, 4.2), center + Vector2(-4.2, 0)])
		draw_colored_polygon(diamond, Color("eec97e"))
		draw_circle(center, 1.4, Color("7a5c22"))
	# Important NPCs move: their marker follows their CURRENT position, not JSON spawn.
	for npc_actor in game.active_npcs:
		if not is_instance_valid(npc_actor):
			continue
		if str(npc_actor.npc_info.get("special", "")) == "":
			continue
		var npc_cell: Vector2i = game.area.world_tile(npc_actor.position)
		var npc_point: Vector2 = _point_for_cell(npc_cell)
		draw_circle(npc_point, 4.4, Color(0.35, 0.75, 0.95, 0.30))
		draw_circle(npc_point, 2.6, Color("9fd8f5"))
		draw_circle(npc_point + Vector2(-0.8, -0.8), 1.0, Color.WHITE)
	# Scouting respects LOS and only shows presently verified discoveries.
	if game.scout_tracker != null and game.scout_tracker.active():
		for entry in game.scout_tracker.visible_markers(game):
			var tile: Vector2i = game.area.world_tile(entry["position"])
			var ink: Color = Color("e78755") if bool(entry["danger"]) else (Color("efd47d") if str(entry["kind"]) == "enemy" else Color("8ce2a1"))
			draw_circle(_point_for_cell(tile), 3.3 if bool(entry["danger"]) else 2.6, ink)
	if game.player != null:
		var player_cell: Vector2i = game.area.world_tile(game.player.position)
		var pointer: Vector2 = _point_for_cell(player_cell)
		var pulse: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) / 420.0)
		draw_circle(pointer, 8.0 + 2.0 * pulse, Color(0.45, 0.95, 0.72, 0.16))
		draw_circle(pointer, 5.2, Color(0.04, 0.15, 0.16, 0.92))
		draw_circle(pointer, 3.6, Color("75f3b9"))
		draw_circle(pointer + Vector2(-1.1, -1.1), 1.3, Color.WHITE)
		draw_arc(pointer, 7.2, 0.0, TAU, 28, Color("ebdfb2"), 1.2, true)
	# Compass rose, top centre.
	var compass: Vector2 = Vector2(size.x * 0.5, 10.0)
	draw_circle(compass, 6.4, Color(0.03, 0.11, 0.11, 0.92))
	draw_arc(compass, 6.4, 0.0, TAU, 24, Color("d8be82"), 1.0, true)
	draw_colored_polygon(PackedVector2Array([compass + Vector2(0, -5), compass + Vector2(2, 1), compass + Vector2(-2, 1)]), Color("f0d696"))
