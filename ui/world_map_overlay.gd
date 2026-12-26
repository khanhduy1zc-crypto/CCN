extends Control
class_name WorldMapOverlay025

const MAP_RES: int = 220
const PANEL_MAX_W: float = 860.0
const PANEL_MAX_H: float = 680.0
const StoryQuestsScript: GDScript = preload("res://modules/story_quests.gd")

var game: Node
var backdrop: ColorRect
var panel: PanelContainer
var title_label: Label
var legend_bar: HFlowContainer
var close_button: Button
var map_canvas: Control
var map_texture: ImageTexture
var _terrain_maps: Dictionary = {}
var _baked_key: String = ""
var _baked_half: float = 105.0
var _redraw_clock: float = 0.0
var _built: bool = false

func setup(main: Node) -> void:
	game = main
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	if not _built:
		_build_ui()
		_built = true
	_layout_panel()
	# The HUD requests a texture when opening the map. Avoid baking it on spawn.

func _build_ui() -> void:
	backdrop = ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.01, 0.03, 0.04, 0.64)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.022, 0.078, 0.086, 0.96)
	style.border_color = Color(0.69, 0.57, 0.33, 0.94)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	style.shadow_size = 10
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)

	title_label = Label.new()
	title_label.text = "BẢN ĐỒ THANH MAO SƠN"
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.clip_text = true
	title_label.add_theme_font_size_override("font_size", 17)
	title_label.add_theme_color_override("font_color", Color(0.96, 0.93, 0.85))
	title_label.add_theme_color_override("font_outline_color", Color(0.02, 0.07, 0.08, 0.92))
	title_label.add_theme_constant_override("outline_size", 2)
	header.add_child(title_label)

	close_button = _make_button("Đóng [M / Esc]", _on_close_pressed)
	close_button.custom_minimum_size = Vector2(138.0, 30.0)
	header.add_child(close_button)

	map_canvas = Control.new()
	map_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	map_canvas.clip_contents = true
	map_canvas.draw.connect(_draw_map_canvas)
	vbox.add_child(map_canvas)

	legend_bar = HFlowContainer.new()
	legend_bar.alignment = FlowContainer.ALIGNMENT_CENTER
	legend_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	legend_bar.add_theme_constant_override("h_separation", 14)
	legend_bar.add_theme_constant_override("v_separation", 4)
	vbox.add_child(legend_bar)
	for entry in [
		[Color("f6d687"), "Công trình"],
		[Color("83c9ef"), "NPC"],
		[Color("e6423d"), "Thủ lĩnh"],
		[Color("ffda67"), "Mục tiêu"],
		[Color("66f0c8"), "Bạn"]
	]:
		legend_bar.add_child(_make_legend_item(entry[0], entry[1]))

func _make_legend_item(swatch_color: Color, label_text: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	var swatch_wrap: CenterContainer = CenterContainer.new()
	var swatch: Panel = Panel.new()
	swatch.custom_minimum_size = Vector2(10.0, 10.0)
	var sw_style: StyleBoxFlat = StyleBoxFlat.new()
	sw_style.bg_color = swatch_color
	sw_style.border_color = Color(0.06, 0.09, 0.10, 0.95)
	sw_style.set_border_width_all(1)
	sw_style.set_corner_radius_all(2)
	swatch.add_theme_stylebox_override("panel", sw_style)
	swatch_wrap.add_child(swatch)
	row.add_child(swatch_wrap)
	var lbl: Label = Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(0.90, 0.85, 0.72))
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.07, 0.08, 0.92))
	lbl.add_theme_constant_override("outline_size", 2)
	row.add_child(lbl)
	return row

func _make_button(text: String, call: Callable) -> Button:
	var btn: Button = Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(call)
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = Color(0.045, 0.14, 0.15, 0.95)
	normal.border_color = Color(0.56, 0.50, 0.34, 0.85)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	normal.content_margin_left = 8
	normal.content_margin_right = 8
	btn.add_theme_stylebox_override("normal", normal)
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.10, 0.29, 0.29, 0.96)
	btn.add_theme_stylebox_override("hover", hover)
	var pressed_style: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed_style.bg_color = Color(0.12, 0.35, 0.29, 0.98)
	btn.add_theme_stylebox_override("pressed", pressed_style)
	btn.add_theme_color_override("font_color", Color("e9dcb8"))
	btn.add_theme_font_size_override("font_size", 14)
	return btn

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _built:
		_layout_panel()

func _layout_panel() -> void:
	if panel == null:
		return
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = Vector2(1280.0, 720.0)
	var pw: float = minf(PANEL_MAX_W, maxf(320.0, vp.x - 24.0))
	var ph: float = minf(PANEL_MAX_H, maxf(260.0, vp.y - 24.0))
	panel.position = Vector2((vp.x - pw) * 0.5, (vp.y - ph) * 0.5)
	panel.size = Vector2(pw, ph)

func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if panel != null and not panel.get_rect().has_point(event.position):
			_on_close_pressed()
			accept_event()

func _on_close_pressed() -> void:
	if game != null and game.get("hud") != null and game.hud.has_method("toggle_world_map"):
		if visible:
			game.hud.toggle_world_map()
	else:
		visible = false

func _process(delta: float) -> void:
	if not visible or game == null:
		return
	_redraw_clock -= delta
	if _redraw_clock <= 0.0:
		_redraw_clock = 0.1
		if game.area != null:
			var expected_key: String = _bake_cache_key(game.area)
			if expected_key != _baked_key:
				refresh_map()
				return
		_update_header_title()
		if map_canvas != null:
			map_canvas.queue_redraw()

func _is_cavern_area(area_node: Variant) -> bool:
	if area_node == null:
		return false
	return str(area_node.get("map_id")) == "bi_dong_hoa_tuu"

func _area_half_extent(area_node: Variant) -> float:
	if area_node != null and area_node.has_method("get_map_half_extent"):
		return maxf(10.0, float(area_node.call("get_map_half_extent")))
	return 105.0

func _bake_cache_key(area_node: Variant) -> String:
	var kind: String = "cavern" if _is_cavern_area(area_node) else "overworld"
	if area_node != null and not area_node.has_method("get_biome_color_at"):
		kind = "2d_" + str(area_node.get("map_id"))
	return "%s_%.1f" % [kind, _area_half_extent(area_node)]

func _update_header_title() -> void:
	if title_label == null or game == null:
		return
	var zone_name: String = "Thanh Mao Sơn"
	if game.area != null and game.area.get("map_data") is Dictionary:
		zone_name = str(game.area.map_data.get("name", zone_name))
	var chapter_text: String = ""
	if game.get("save_data") != null:
		var obj: Dictionary = StoryQuestsScript.current_objective(game.save_data)
		chapter_text = str(obj.get("chapter", ""))
	if _is_cavern_area(game.area):
		title_label.text = "BÍ ĐỘNG HOA TỬU HÀNH GIẢ  ·  %s" % (chapter_text if chapter_text != "" else zone_name)
	elif chapter_text != "":
		title_label.text = "%s  |  %s" % [chapter_text, zone_name]
	else:
		title_label.text = "THANH MAO SƠN  ·  %s" % zone_name

func refresh_map() -> void:
	if game == null or game.area == null:
		return
	_layout_panel()
	_update_header_title()
	var area_node = game.area
	var half: float = _area_half_extent(area_node)
	var key: String = _bake_cache_key(area_node)
	_baked_half = half
	if map_texture != null and _baked_key == key:
		if map_canvas != null:
			map_canvas.queue_redraw()
		return
	_baked_key = key
	if area_node.has_method("get_biome_color_at"):
		# Terrain is fixed. Moving actors and story markers are drawn separately.
		if not _terrain_maps.has(key):
			_bake_3d_texture(area_node, half)
			_terrain_maps[key] = map_texture
		else:
			map_texture = _terrain_maps[key]
	else:
		_bake_2d_texture(area_node)
	if map_canvas != null:
		map_canvas.queue_redraw()

func _bake_3d_texture(area_node: Variant, half: float) -> void:
	var has_height: bool = area_node.has_method("get_terrain_height")
	var has_water: bool = area_node.has_method("is_water_blocked")
	var is_cavern: bool = _is_cavern_area(area_node)
	var count: int = MAP_RES * MAP_RES
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(count)
	var waters: PackedByteArray = PackedByteArray()
	waters.resize(count)
	var base_colors: PackedColorArray = PackedColorArray()
	base_colors.resize(count)

	for py in range(MAP_RES):
		var wz: float = lerpf(-half, half, (float(py) + 0.5) / float(MAP_RES))
		for px in range(MAP_RES):
			var wx: float = lerpf(-half, half, (float(px) + 0.5) / float(MAP_RES))
			var idx: int = py * MAP_RES + px
			var col: Color = area_node.call("get_biome_color_at", wx, wz)
			var h: float = float(area_node.call("get_terrain_height", wx, wz)) if has_height else 0.8
			var water: bool = bool(area_node.call("is_water_blocked", wx, wz, false)) if has_water else false
			heights[idx] = h
			waters[idx] = 1 if water else 0
			base_colors[idx] = col

	var contour_step: float = 0.90 if is_cavern else 0.72
	var img: Image = Image.create(MAP_RES, MAP_RES, false, Image.FORMAT_RGBA8)
	for py in range(MAP_RES):
		var wz: float = lerpf(-half, half, (float(py) + 0.5) / float(MAP_RES))
		for px in range(MAP_RES):
			var wx: float = lerpf(-half, half, (float(px) + 0.5) / float(MAP_RES))
			var idx: int = py * MAP_RES + px
			var col: Color = base_colors[idx]
			if waters[idx] == 1:
				var edge: bool = false
				if px > 0 and waters[idx - 1] == 0:
					edge = true
				elif px + 1 < MAP_RES and waters[idx + 1] == 0:
					edge = true
				elif py > 0 and waters[idx - MAP_RES] == 0:
					edge = true
				elif py + 1 < MAP_RES and waters[idx + MAP_RES] == 0:
					edge = true
				if edge:
					col = Color("5ca9bd")
				else:
					var ripple: float = 0.5 + 0.5 * sin(wx * 0.30 + wz * 0.22)
					col = Color("296b80").lerp(Color("4392a8"), ripple * 0.55)
			else:
				var h: float = heights[idx]
				col = col.lightened(clampf((h - 0.8) * 0.022, -0.04, 0.12))
				if has_height:
					var band: int = int(floor(h / contour_step))
					var is_contour: bool = false
					if px > 0 and waters[idx - 1] == 0 and int(floor(heights[idx - 1] / contour_step)) != band:
						is_contour = true
					elif py > 0 and waters[idx - MAP_RES] == 0 and int(floor(heights[idx - MAP_RES] / contour_step)) != band:
						is_contour = true
					if is_contour:
						col = col.lerp(Color(0.06, 0.11, 0.10), 0.32)
			img.set_pixel(px, py, col)
	map_texture = ImageTexture.create_from_image(img)

func _bake_2d_texture(area_node: Variant) -> void:
	var width: int = int(area_node.get("map_width"))
	var height: int = int(area_node.get("map_height"))
	if width <= 0 or height <= 0:
		return
	var img: Image = Image.create(width, height, false, Image.FORMAT_RGBA8)
	for y in range(height):
		for x in range(width):
			var tile_id: String = area_node.tile_char(Vector2i(x, y))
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
	map_texture = ImageTexture.create_from_image(img)

func _world_to_canvas(wx: float, wz: float, map_rect: Rect2) -> Vector2:
	var span: float = maxf(1.0, _baked_half * 2.0)
	var u: float = clampf((wx + _baked_half) / span, 0.0, 1.0)
	var v: float = clampf((wz + _baked_half) / span, 0.0, 1.0)
	return Vector2(map_rect.position.x + u * map_rect.size.x, map_rect.position.y + v * map_rect.size.y)

func _draw_outlined_text(font: Font, center_pos: Vector2, text: String, font_size: int, color: Color, box_width: float = 180.0) -> void:
	if font == null or text == "":
		return
	var draw_pos: Vector2 = Vector2(center_pos.x - box_width * 0.5, center_pos.y)
	var outline: Color = Color(0.02, 0.05, 0.06, 0.94)
	for offset in [Vector2(-1.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, -1.0), Vector2(0.0, 1.0)]:
		map_canvas.draw_string(font, draw_pos + offset, text, HORIZONTAL_ALIGNMENT_CENTER, box_width, font_size, outline)
	map_canvas.draw_string(font, draw_pos, text, HORIZONTAL_ALIGNMENT_CENTER, box_width, font_size, color)

func _draw_map_canvas() -> void:
	if map_canvas == null:
		return
	var csize: Vector2 = map_canvas.size
	if csize.x < 16.0 or csize.y < 16.0:
		return
	var side: float = maxf(64.0, minf(csize.x - 44.0, csize.y - 34.0))
	var map_rect: Rect2 = Rect2((csize.x - side) * 0.5, (csize.y - side) * 0.5, side, side)
	var font: Font = ThemeDB.fallback_font

	map_canvas.draw_rect(map_rect.grow(3.0), Color(0.015, 0.052, 0.060, 0.95), true)
	if map_texture != null:
		map_canvas.draw_texture_rect(map_texture, map_rect, false)
	else:
		map_canvas.draw_rect(map_rect, Color("203c35"), true)

	var grid_col: Color = Color(0.90, 0.84, 0.66, 0.13)
	for i in range(1, 4):
		var t: float = float(i) * 0.25
		var gx: float = map_rect.position.x + map_rect.size.x * t
		var gy: float = map_rect.position.y + map_rect.size.y * t
		map_canvas.draw_line(Vector2(gx, map_rect.position.y), Vector2(gx, map_rect.end.y), grid_col, 1.0)
		map_canvas.draw_line(Vector2(map_rect.position.x, gy), Vector2(map_rect.end.x, gy), grid_col, 1.0)

	map_canvas.draw_rect(map_rect, Color("b09255"), false, 2.0)

	_draw_outlined_text(font, Vector2(map_rect.position.x + side * 0.5, map_rect.position.y - 5.0), "B", 12, Color("f0d894"), 32.0)
	_draw_outlined_text(font, Vector2(map_rect.position.x + side * 0.5, map_rect.end.y + 13.0), "N", 12, Color("d4c494"), 32.0)
	_draw_outlined_text(font, Vector2(map_rect.position.x - 12.0, map_rect.position.y + side * 0.5 + 4.0), "T", 12, Color("d4c494"), 24.0)
	_draw_outlined_text(font, Vector2(map_rect.end.x + 12.0, map_rect.position.y + side * 0.5 + 4.0), "Đ", 12, Color("d4c494"), 24.0)

	if game == null or game.area == null:
		return

	var label_entries: Array[Dictionary] = []
	var objective_id: String = StoryQuestsScript.map_target_id(game.save_data, _is_cavern_area(game.area))
	var objective_pos := Vector2.INF
	var objective_name := ""

	if _is_cavern_area(game.area):
		var cav_pt: Vector2 = _world_to_canvas(0.0, -_baked_half * 0.78, map_rect)
		label_entries.append({"priority": 2, "pos": cav_pt, "text": "BÍ ĐỘNG HOA TỬU HÀNH GIẢ", "size": 13, "color": Color("96f0d2"), "width": 240.0})
	else:
		var zones: Array[Array] = [
			[0.0, 86.0, "CỔ NGUYỆT SƠN TRẠI"],
			[66.0, 74.0, "NGOẠI TRẠI · KHE SUỐI"],
			[-56.0, 74.0, "CHỢ DƯỚI CHÂN NÚI"],
			[0.0, -52.0, "NÚI THANH MAO"]
		]
		for z in zones:
			var zpt: Vector2 = _world_to_canvas(float(z[0]), float(z[1]), map_rect)
			label_entries.append({"priority": 2, "pos": zpt, "text": str(z[2]), "size": 11, "color": Color(0.96, 0.90, 0.72, 0.94), "width": 190.0})

	var buildings_val: Variant = game.area.get("buildings_meta")
	if buildings_val is Array:
		for b in buildings_val:
			if not (b is Dictionary):
				continue
			var b_label: String = str(b.get("label", ""))
			var b_interact: String = str(b.get("interact", ""))
			if b_label == "" or b_interact == "":
				continue
			var bpos: Vector3 = b.get("pos", Vector3.ZERO)
			var pt: Vector2 = _world_to_canvas(bpos.x, bpos.z, map_rect)
			_draw_building_icon(pt)
			if not objective_id.is_empty() and b.get("id") == objective_id:
				objective_pos = pt
				objective_name = b_label
				continue
			label_entries.append({"priority": 3, "pos": pt + Vector2(0.0, -8.0), "text": b_label, "size": 10, "color": Color("f8dfa0"), "width": 140.0})

	if game.get("active_npcs") is Array:
		for npc_actor in game.active_npcs:
			if not is_instance_valid(npc_actor):
				continue
			var info: Variant = npc_actor.get("npc_info")
			if not (info is Dictionary):
				continue
			if str(info.get("special", "")) == "":
				continue
			var np: Vector3 = npc_actor.global_position
			var pt: Vector2 = _world_to_canvas(np.x, np.z, map_rect)
			map_canvas.draw_circle(pt, 4.4, Color(0.03, 0.11, 0.14, 0.92))
			map_canvas.draw_circle(pt, 3.0, Color("83c9ef"))
			var npc_name: String = str(info.get("name", ""))
			if npc_name != "":
				label_entries.append({"priority": 4, "pos": pt + Vector2(0.0, 12.0), "text": npc_name, "size": 9, "color": Color("a9e3ff"), "width": 140.0})

	if game.get("active_enemies") is Array:
		for enemy in game.active_enemies:
			if not is_instance_valid(enemy):
				continue
			if not enemy.has_method("is_boss") or not bool(enemy.call("is_boss")):
				continue
			if str(enemy.get("state")) == "dead" or float(enemy.get("hp")) <= 0.0:
				continue
			var ep: Vector3 = enemy.global_position
			var pt: Vector2 = _world_to_canvas(ep.x, ep.z, map_rect)
			_draw_boss_crown(pt)
			var bname: String = str(enemy.call("display_title")) if enemy.has_method("display_title") else "Boss"
			if not objective_id.is_empty() and enemy.spec.get("id") == objective_id:
				objective_pos = pt
				objective_name = bname
				continue
			label_entries.append({"priority": 0, "pos": pt + Vector2(0.0, -9.0), "text": bname, "size": 11, "color": Color("ff9e96"), "width": 170.0})

	var placed_rects: Array[Rect2] = []
	if objective_pos.is_finite():
		map_canvas.draw_arc(objective_pos, 11.0, 0, TAU, 32, Color("211604"), 4.0, true)
		map_canvas.draw_arc(objective_pos, 11.0, 0, TAU, 32, Color("ffda67"), 2.0, true)
		placed_rects.append(Rect2(objective_pos - Vector2.ONE * 12, Vector2.ONE * 24))
		label_entries.append({"priority": -1, "pos": objective_pos + Vector2(0, -17), "text": objective_name, "size": 12, "color": Color("ffe596"), "width": 198.0})
	var compass_center: Vector2 = Vector2(map_rect.end.x - 24.0, map_rect.position.y + 24.0)
	placed_rects.append(Rect2(compass_center - Vector2(18.0, 18.0), Vector2(36.0, 36.0)))

	if game.get("player") != null and is_instance_valid(game.player):
		var pp: Vector3 = game.player.global_position
		var pt: Vector2 = _world_to_canvas(pp.x, pp.z, map_rect)
		var dir_val: Variant = game.player.get("facing")
		var dir3: Vector3 = dir_val if dir_val is Vector3 else Vector3(0.0, 0.0, 1.0)
		var aim2: Vector2 = Vector2(dir3.x, dir3.z)
		if aim2.length_squared() < 0.001:
			aim2 = Vector2(0.0, 1.0)
		else:
			aim2 = aim2.normalized()
		var perp: Vector2 = Vector2(-aim2.y, aim2.x)
		var tip: Vector2 = pt + aim2 * 13.5
		var w1: Vector2 = pt + aim2 * 3.5 - perp * 5.0
		var w2: Vector2 = pt + aim2 * 3.5 + perp * 5.0
		var arrow_pts: PackedVector2Array = PackedVector2Array([tip, w1, w2])
		map_canvas.draw_colored_polygon(arrow_pts, Color("b8ffea"))
		map_canvas.draw_polyline(PackedVector2Array([tip, w1, w2, tip]), Color(0.03, 0.14, 0.12, 0.95), 1.3)
		map_canvas.draw_circle(pt, 6.0, Color(0.04, 0.15, 0.16, 0.95))
		map_canvas.draw_circle(pt, 4.0, Color("66f0c8"))
		map_canvas.draw_arc(pt, 6.2, 0.0, TAU, 24, Color("ebdfb2"), 1.2)
		placed_rects.append(Rect2(pt - Vector2(10.0, 10.0), Vector2(20.0, 20.0)))
		label_entries.append({"priority": 1, "pos": pt + Vector2(0.0, -13.0), "text": "Bạn", "size": 10, "color": Color("9effe2"), "width": 80.0})

	_draw_deconflicted_labels(font, map_rect, label_entries, placed_rects)
	_draw_compass_rose(font, compass_center)

func _draw_deconflicted_labels(font: Font, map_rect: Rect2, entries: Array[Dictionary], placed_rects: Array[Rect2]) -> void:
	if font == null:
		return
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("priority", 9)) < int(b.get("priority", 9))
	)
	var offsets: Array[Vector2] = [Vector2.ZERO, Vector2(0.0, -14.0), Vector2(0.0, 14.0), Vector2(-18.0, 0.0), Vector2(18.0, 0.0), Vector2(0.0, 46.0), Vector2(0.0, -36.0)]
	for entry in entries:
		var text: String = str(entry.get("text", ""))
		if text == "":
			continue
		var font_size: int = int(entry.get("size", 11))
		var box_width: float = float(entry.get("width", 160.0))
		var base_pos: Vector2 = entry.get("pos", Vector2.ZERO)
		var priority: int = int(entry.get("priority", 4))
		var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var pill_w: float = minf(box_width, text_size.x + 10.0)
		var pill_h: float = float(font_size) + 5.0
		var chosen_pos: Vector2 = base_pos
		var chosen_rect: Rect2 = Rect2()
		var placed: bool = false
		for off in offsets:
			var cand_pos: Vector2 = base_pos + off
			var min_x: float = map_rect.position.x + pill_w * 0.5 + 3.0
			var max_x: float = map_rect.end.x - pill_w * 0.5 - 3.0
			if min_x <= max_x:
				cand_pos.x = clampf(cand_pos.x, min_x, max_x)
			cand_pos.y = clampf(cand_pos.y, map_rect.position.y + pill_h + 2.0, map_rect.end.y - 4.0)
			var cand_rect := Rect2(cand_pos.x - pill_w * 0.5, cand_pos.y - float(font_size) - 1.0, pill_w, pill_h)
			var collides: bool = false
			for prev in placed_rects:
				if cand_rect.intersects(prev):
					collides = true
					break
			if not collides:
				chosen_pos = cand_pos
				chosen_rect = cand_rect
				placed = true
				break
		if not placed:
			if priority > 0:
				continue
			# A boss or gateway can be at the very edge of the map.
			chosen_pos.x = clampf(base_pos.x, map_rect.position.x + pill_w * 0.5, map_rect.end.x - pill_w * 0.5)
			chosen_pos.y = clampf(base_pos.y, map_rect.position.y + pill_h, map_rect.end.y - 4.0)
			chosen_rect = Rect2(chosen_pos.x - pill_w * 0.5, chosen_pos.y - float(font_size) - 1.0, pill_w, pill_h)
		placed_rects.append(chosen_rect)
		map_canvas.draw_rect(chosen_rect, Color(0.015, 0.052, 0.060, 0.78), true)
		map_canvas.draw_rect(chosen_rect, Color(0.69, 0.57, 0.33, 0.38), false, 1.0)
		_draw_outlined_text(font, chosen_pos, text, font_size, entry.get("color", Color.WHITE), box_width)

func _draw_compass_rose(font: Font, center: Vector2) -> void:
	var r: float = 13.0
	map_canvas.draw_circle(center, r + 2.0, Color(0.015, 0.052, 0.060, 0.86))
	map_canvas.draw_arc(center, r + 1.5, 0.0, TAU, 32, Color(0.69, 0.57, 0.33, 0.88), 1.3, true)
	map_canvas.draw_arc(center, r - 3.5, 0.0, TAU, 24, Color(0.69, 0.57, 0.33, 0.35), 1.0, true)
	# North needle (gold)
	var n_pts := PackedVector2Array([center + Vector2(0.0, -r + 1.0), center + Vector2(3.2, 0.0), center + Vector2(-3.2, 0.0)])
	map_canvas.draw_colored_polygon(n_pts, Color("f0d894"))
	# South, East, West needles (bronze)
	var s_pts := PackedVector2Array([center + Vector2(0.0, r - 1.0), center + Vector2(2.6, 0.0), center + Vector2(-2.6, 0.0)])
	map_canvas.draw_colored_polygon(s_pts, Color("8a7243"))
	var e_pts := PackedVector2Array([center + Vector2(r - 1.0, 0.0), center + Vector2(0.0, 2.6), center + Vector2(0.0, -2.6)])
	map_canvas.draw_colored_polygon(e_pts, Color("8a7243"))
	var w_pts := PackedVector2Array([center + Vector2(-r + 1.0, 0.0), center + Vector2(0.0, 2.6), center + Vector2(0.0, -2.6)])
	map_canvas.draw_colored_polygon(w_pts, Color("8a7243"))
	map_canvas.draw_circle(center, 2.2, Color("f0d894"))
	_draw_outlined_text(font, center + Vector2(0.0, -r - 3.0), "B", 9, Color("f0d894"), 20.0)

func _draw_building_icon(pt: Vector2) -> void:
	var base: Rect2 = Rect2(pt + Vector2(-4.0, -1.0), Vector2(8.0, 5.0))
	map_canvas.draw_rect(base.grow(1.2), Color(0.06, 0.08, 0.08, 0.92), true)
	map_canvas.draw_rect(base, Color("e3ba6b"), true)
	var roof: PackedVector2Array = PackedVector2Array([
		pt + Vector2(0.0, -5.5),
		pt + Vector2(5.8, -0.8),
		pt + Vector2(-5.8, -0.8)
	])
	map_canvas.draw_colored_polygon(roof, Color("f6d687"))
	map_canvas.draw_polyline(PackedVector2Array([roof[0], roof[1], roof[2], roof[0]]), Color(0.18, 0.12, 0.04, 0.95), 1.0)

func _draw_boss_crown(pt: Vector2) -> void:
	map_canvas.draw_circle(pt, 9.5, Color(0.86, 0.15, 0.15, 0.34))
	var crown: PackedVector2Array = PackedVector2Array([
		pt + Vector2(-6.0, 4.0),
		pt + Vector2(-6.5, -3.5),
		pt + Vector2(-2.5, 0.0),
		pt + Vector2(0.0, -5.5),
		pt + Vector2(2.5, 0.0),
		pt + Vector2(6.5, -3.5),
		pt + Vector2(6.0, 4.0)
	])
	map_canvas.draw_colored_polygon(crown, Color("e6423d"))
	var outline: PackedVector2Array = crown.duplicate()
	outline.append(crown[0])
	map_canvas.draw_polyline(outline, Color("ffd6cc"), 1.2)
	map_canvas.draw_circle(pt + Vector2(0.0, 1.5), 1.6, Color("ffe89e"))
