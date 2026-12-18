extends Control
class_name MiniMapController0212

const WIDTH: float = 206.0
const HEIGHT: float = 145.0
const MAP_INSET: float = 11.0

var game: Node
var backing: ImageTexture
var _terrain_maps: Dictionary = {}
var previous_area: String = ""
var map_render_key: String = ""
var _half_extent: float = 105.0
var landmarks: Array = []
var named_npcs: Array = []
var redraw_clock: float = 0.0

func setup(main: Node) -> void:
	game = main
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	size = Vector2(WIDTH, HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Bản đồ khu vực (bấm để mở bản đồ lớn) · Ngọc: bạn · Vàng: công trình · Lam: NPC · Đỏ: Boss"
	refresh_area()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if game != null and game.get("hud") != null and game.hud.has_method("toggle_world_map"):
			game.hud.toggle_world_map()
			accept_event()

func _is_world_3d() -> bool:
	return game != null and game.area != null and game.area.has_method("get_biome_color_at")

func _render_key_for(w3d: Variant) -> String:
	var mid: String = str(w3d.get("map_id")) if w3d != null else ""
	return "cavern" if mid == "bi_dong_hoa_tuu" else "overworld"

func refresh_area() -> void:
	if game == null or game.area == null:
		return
	if _is_world_3d():
		_refresh_area_3d()
		return
	var world: AreaView021 = game.area
	previous_area = world.map_id
	var width: int = world.map_width
	var height: int = world.map_height
	var img: Image = Image.create(width, height, false, Image.FORMAT_RGBA8)
	for y in range(height):
		for x in range(width):
			var tile_id: String = world.tile_char(Vector2i(x, y))
			var color: Color = Color("27483f")
			if tile_id in ["W", "w"]:
				color = Color("315b68")
			elif tile_id == "X":
				color = Color("586059")
			elif tile_id in ["R", "r", "P", "p"]:
				color = Color("877b58")
			elif tile_id in ["D", "d"]:
				color = Color("6a6047")
			img.set_pixel(x, y, color)
	backing = ImageTexture.create_from_image(img)
	landmarks.clear()
	named_npcs.clear()
	var objects: Dictionary = world.map_data.get("objects", {})
	for item in objects.get("buildings", []):
		if str(item.get("label", "")) != "" and str(item.get("interact", "")) != "":
			landmarks.append(item)
	for npc in objects.get("npcs", []):
		if str(npc.get("special", "")) != "":
			named_npcs.append(npc)
	queue_redraw()

func _refresh_area_3d() -> void:
	var w3d = game.area
	previous_area = str(w3d.get("map_id"))
	map_render_key = _render_key_for(w3d)
	var half: float = float(w3d.get_map_half_extent()) if w3d.has_method("get_map_half_extent") else 105.0
	_half_extent = maxf(10.0, half)
	if not _terrain_maps.has(map_render_key):
		_terrain_maps[map_render_key] = _bake_terrain(w3d)
	backing = _terrain_maps[map_render_key]
	landmarks.clear()
	for building in w3d.buildings_meta:
		if str(building.get("label", "")) != "" and str(building.get("interact", "")) != "":
			landmarks.append(building)
	queue_redraw()

func _bake_terrain(w3d: Node) -> ImageTexture:
	var has_water: bool = w3d.has_method("is_water_blocked")
	var res: int = 96
	var img: Image = Image.create(res, res, false, Image.FORMAT_RGBA8)
	for py in range(res):
		var wz: float = lerpf(-_half_extent, _half_extent, (float(py) + 0.5) / float(res))
		for px in range(res):
			var wx: float = lerpf(-_half_extent, _half_extent, (float(px) + 0.5) / float(res))
			var col: Color = w3d.get_biome_color_at(wx, wz)
			if has_water and w3d.is_water_blocked(wx, wz, false):
				col = Color("31697c")
			img.set_pixel(px, py, col)
	return ImageTexture.create_from_image(img)

func _point_for_xz(wx: float, wz: float) -> Vector2:
	var usable_w: float = size.x - MAP_INSET * 2.0
	var usable_h: float = size.y - MAP_INSET * 2.0
	var half: float = _half_extent
	return Vector2(MAP_INSET + clampf((wx + half) / (half * 2.0), 0.0, 1.0) * usable_w,
		MAP_INSET + clampf((wz + half) / (half * 2.0), 0.0, 1.0) * usable_h)

func _process(delta: float) -> void:
	if game == null or game.area == null:
		return
	if not _is_world_3d() and previous_area != game.area.map_id:
		refresh_area()
	elif _is_world_3d():
		var next_key: String = _render_key_for(game.area)
		if backing == null or map_render_key != next_key:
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
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.10, 0.12, 0.94), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color("a98e59"), false, 2.0)
	if game == null or game.area == null or backing == null:
		return
	var rect: Rect2 = Rect2(Vector2(MAP_INSET, MAP_INSET), size - Vector2.ONE * MAP_INSET * 2.0)
	draw_texture_rect(backing, rect, false)
	if _is_world_3d():
		_draw_3d_overlay()
		_draw_north_compass()
		return
	for building in landmarks:
		var cell: Vector2i = Vector2i(int(building.get("x", 0)), int(building.get("y", 0)))
		var center: Vector2 = _point_for_cell(cell)
		draw_rect(Rect2(center - Vector2.ONE * 2.5, Vector2.ONE * 5.0), Color("e3ba6b"), true)
	# Important NPCs move: their marker follows their CURRENT position, not JSON spawn.
	for npc_actor in game.active_npcs:
		if not is_instance_valid(npc_actor):
			continue
		if str(npc_actor.npc_info.get("special", "")) == "":
			continue
		var npc_cell: Vector2i = game.area.world_tile(npc_actor.position)
		draw_circle(_point_for_cell(npc_cell), 2.5, Color("83c9ef"))
	# Scouting respects LOS and only shows presently verified discoveries.
	if game.scout_tracker != null and game.scout_tracker.active():
		for entry in game.scout_tracker.visible_markers(game):
			var tile: Vector2i = game.area.world_tile(entry["position"])
			var ink: Color = Color("e78755") if bool(entry["danger"]) else (Color("efd47d") if str(entry["kind"]) == "enemy" else Color("8ce2a1"))
			draw_circle(_point_for_cell(tile), 3.3 if bool(entry["danger"]) else 2.6, ink)
	if game.player != null:
		var player_cell: Vector2i = game.area.world_tile(game.player.position)
		var pointer: Vector2 = _point_for_cell(player_cell)
		draw_circle(pointer, 5.0, Color(0.04, 0.15, 0.16, 0.9))
		draw_circle(pointer, 3.2, Color("66f0c8"))
	_draw_north_compass()

func _draw_north_compass() -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var cx: float = size.x * 0.5
	var badge: Rect2 = Rect2(cx - 9.0, 1.0, 18.0, 12.0)
	draw_rect(badge, Color(0.03, 0.10, 0.11, 0.95), true)
	draw_rect(badge, Color("a98e59"), false, 1.0)
	draw_string(font, Vector2(cx - 9.0, 11.0), "B", HORIZONTAL_ALIGNMENT_CENTER, 18.0, 10, Color("f2d78f"))

func _draw_3d_overlay() -> void:
	var objective_id: String = StoryQuests025.map_target_id(game.save_data, map_render_key == "cavern")
	var objective_pos := Vector2.INF
	for building in landmarks:
		var bpos: Vector3 = building.get("pos", Vector3.ZERO)
		var center: Vector2 = _point_for_xz(bpos.x, bpos.z)
		draw_rect(Rect2(center - Vector2.ONE * 2.5, Vector2.ONE * 5.0), Color("e3ba6b"), true)
		if not objective_id.is_empty() and building.get("id") == objective_id:
			objective_pos = center
	for npc_actor in game.active_npcs:
		if not is_instance_valid(npc_actor):
			continue
		if str(npc_actor.npc_info.get("special", "")) == "":
			continue
		var np: Vector3 = npc_actor.global_position
		draw_circle(_point_for_xz(np.x, np.z), 2.5, Color("83c9ef"))
	if game.scout_tracker != null and game.scout_tracker.active():
		for entry in game.scout_tracker.visible_markers(game):
			var mp: Vector3 = entry["position"]
			var ink: Color = Color("e78755") if bool(entry["danger"]) else (Color("efd47d") if str(entry["kind"]) == "enemy" else Color("8ce2a1"))
			draw_circle(_point_for_xz(mp.x, mp.z), 3.3 if bool(entry["danger"]) else 2.6, ink)
	if game.get("active_enemies") is Array:
		for enemy in game.active_enemies:
			if not is_instance_valid(enemy):
				continue
			if not enemy.has_method("is_boss") or not bool(enemy.call("is_boss")):
				continue
			if str(enemy.get("state")) == "dead" or float(enemy.get("hp")) <= 0.0:
				continue
			var ep: Vector3 = enemy.global_position
			var bp: Vector2 = _point_for_xz(ep.x, ep.z)
			if not objective_id.is_empty() and enemy.spec.get("id") == objective_id:
				objective_pos = bp
			var r: float = 4.2
			var diamond: PackedVector2Array = PackedVector2Array([
				bp + Vector2(0.0, -r),
				bp + Vector2(r, 0.0),
				bp + Vector2(0.0, r),
				bp + Vector2(-r, 0.0)
			])
			draw_colored_polygon(diamond, Color("e84540"))
			draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), Color("ffd8ce"), 1.0)
	if objective_pos.is_finite():
		draw_arc(objective_pos, 7, 0, TAU, 26, Color("251d0a"), 4.0, true)
		draw_arc(objective_pos, 7, 0, TAU, 26, Color("ffda67"), 2.0, true)
	if game.player != null:
		var pp: Vector3 = game.player.global_position
		var pointer: Vector2 = _point_for_xz(pp.x, pp.z)
		draw_circle(pointer, 5.0, Color(0.04, 0.15, 0.16, 0.9))
		draw_circle(pointer, 3.2, Color("66f0c8"))
		var dir3: Vector3 = game.player.facing
		var aim2 := Vector2(dir3.x, dir3.z).normalized()
		if aim2.length_squared() > 0.01:
			draw_line(pointer, pointer + aim2 * 7.5, Color("99ffe0"), 2.0)
		draw_arc(pointer, 7.0, 0.0, TAU, 24, Color("ebdfb2"), 1.0)
