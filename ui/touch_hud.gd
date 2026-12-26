extends Control
class_name TouchHud021

const StoryQuestsScript: GDScript = preload("res://modules/story_quests.gd")
const WorldMapScript: GDScript = preload("res://ui/world_map_overlay.gd")
const FlightHud := preload("res://ui/flight_hud.gd")

var game
var joystick: Joystick021
var mobile_controls: Array[Control] = []
var buttons: Dictionary = {}
var skill_buttons: Array[Button] = []
var skill_key_labels: Array[Label] = []
var skill_cd_labels: Array[Label] = []
var header_left: Label
var player_name: Label
var player_stats: Label
var essence_stats: Label
var flight: FlightHud
var combo_label: Label
var combo_bar: ProgressBar
var quest_goal: Label
var modal_backdrop: ColorRect
var inventory_open := false
var inventory_detail: Label
var nurture_button: Button
var _slot_ids: Array[String] = []
var header_right: Label
var boss_label: Label
var boss_cue: Label
var quest_label: Label
var banner: Label
var toast: Label
var toast_timer: float = 0.0
var banner_timer: float = 0.0
var modal: PanelContainer
var modal_body: VBoxContainer
var modal_title: Label
var dialog_choices: VBoxContainer
var modal_scroll: ScrollContainer
var dialog_text: RichTextLabel
var dialog_portrait: TextureRect
var selected_gu: String = ""
var mode: String = "auto"
var touch_mode: bool = false
var aperture_display: Aperture021
var aperture_text: Label
var minimap: MiniMapController0212
var world_map
var header_panel: Panel
var bottom_panel: Panel
var zone_panel: Panel
var quest_panel: Panel
var hint_panel: Panel
var hint_label: Label
var hp_bar: ProgressBar
var boss_bar: ProgressBar
var essence_bar: ProgressBar
var shield_label: Label
var hero_portrait: TextureRect
var boss_portrait: TextureRect
var boss_portrait_id: String = ""
var _toggle_markers: Array[ColorRect] = []
var _dlg_title: String = ""
var _dlg_line_list: Array = []
var _dlg_options: Array = []
var _dlg_npc_info: Dictionary = {}

func setup(main: Node) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game = main
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_make_ui()
	mode = game.save_data.control_mode
	_layout_all()

func _panel_style(bg: Color = Color(0.022, 0.078, 0.086, 0.94)) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = Color(0.69, 0.57, 0.33, 0.92)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.shadow_color = Color(0, 0, 0, 0.30)
	style.shadow_size = 5
	return style

func _panel() -> Panel:
	var panel: Panel = Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(panel)
	return panel

func _meter(fill: Color) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.min_value = 0.0
	bar.max_value = 100.0
	var background: StyleBoxFlat = StyleBoxFlat.new()
	background.bg_color = Color(0.07, 0.15, 0.17)
	background.set_corner_radius_all(3)
	var progress: StyleBoxFlat = StyleBoxFlat.new()
	progress.bg_color = fill
	progress.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", background)
	bar.add_theme_stylebox_override("fill", progress)
	add_child(bar)
	return bar

func _label(text: String, font_size: int = 17) -> Label:
	var node: Label = Label.new()
	node.text = text
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", Color(0.96, 0.93, 0.85))
	node.add_theme_color_override("font_outline_color", Color(0.02, 0.07, 0.08, 0.9))
	node.add_theme_constant_override("outline_size", 2)
	return node

func _button(text: String, call: Callable) -> Button:
	var node: Button = Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.custom_minimum_size.y = 36
	node.pressed.connect(call)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.14, 0.15, 0.95)
	style.border_color = Color(0.56, 0.50, 0.34, 0.8)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 5
	style.content_margin_right = 5
	node.add_theme_stylebox_override("normal", style)
	var hover: StyleBoxFlat = style.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.10, 0.29, 0.29, 0.96)
	node.add_theme_stylebox_override("hover", hover)
	var pressed_style: StyleBoxFlat = style.duplicate() as StyleBoxFlat
	pressed_style.bg_color = Color(0.12, 0.35, 0.29, 0.98)
	node.add_theme_stylebox_override("pressed", pressed_style)
	node.add_theme_color_override("font_color", Color("e9dcb8"))
	node.add_theme_font_size_override("font_size", 16)
	return node

func _portrait_widget(source: Texture2D) -> TextureRect:
	var image: TextureRect = TextureRect.new()
	image.texture = source
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return image

func _make_ui() -> void:
	header_panel = _panel()
	bottom_panel = _panel()
	zone_panel = _panel()
	quest_panel = _panel()
	hint_panel = _panel()
	player_name = _label("", 16)
	player_name.add_theme_color_override("font_color", Color("f3d498"))
	header_left = _label("", 14)
	player_stats = _label("", 14)
	essence_stats = _label("", 14)
	for label in [player_name, header_left, player_stats, essence_stats]:
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header_right = _label("", 12)
	header_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_right.clip_text = true
	header_right.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hero_portrait = _portrait_widget(ModelPortraitCatalog0222.resource(ModelPortraitCatalog0222.PLAYER_ID))
	hero_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hero_portrait)
	boss_portrait = _portrait_widget(null)
	boss_portrait.visible = false
	boss_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(boss_portrait)
	boss_label = _label("", 16)
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_cue = _label("", 16)
	boss_cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_cue.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boss_cue.add_theme_stylebox_override("normal", _panel_style(Color("0a2029de")))
	boss_cue.hide()
	add_child(boss_cue)
	banner = _label("", 22)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast = _label("", 17)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for notice in [banner, toast]:
		notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		notice.add_theme_constant_override("outline_size", 5)
		notice.add_theme_color_override("font_outline_color", Color("071919"))
	banner.add_theme_color_override("font_color", Color("ffe2a5"))
	for node in [player_name, player_stats, essence_stats, header_left, header_right, boss_label, banner, toast]:
		add_child(node)
	hp_bar = _meter(Color("ed7770"))
	essence_bar = _meter(Color("58d6c3"))
	shield_label = _label("", 13)
	shield_label.clip_text = true
	shield_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(shield_label)
	quest_label = _label("", 13)
	quest_label.add_theme_color_override("font_color", Color("f3d498"))
	quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_label.clip_text = true
	quest_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(quest_label)
	quest_goal = _label("", 14)
	quest_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_goal.clip_text = true
	quest_goal.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(quest_goal)
	hint_label = _label("[K] Túi Cổ  [C] Không Khiếu  [B] Đột phá  [M] Bản đồ  [E] Tương tác", 13)
	hint_label.add_theme_color_override("font_color", Color(0.88, 0.85, 0.75))
	add_child(hint_label)
	boss_bar = _meter(Color("d9a76a"))
	boss_bar.visible = false
	minimap = MiniMapController0212.new()
	add_child(minimap)
	minimap.setup(game)
	joystick = Joystick021.new()
	add_child(joystick)
	mobile_controls.append(joystick)
	flight = FlightHud.new()
	add_child(flight)
	flight.setup(self)
	combo_label = _label("", 15)
	combo_label.add_theme_constant_override("outline_size", 5)
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(combo_label)
	combo_bar = _meter(Color("ffcf79"))
	combo_bar.max_value = 1.0
	combo_bar.hide()
	var actions: Dictionary = {"Đấm": "punch", "Đá": "kick", "Nói": "interact", "Hút": "absorb", "Cổ": "inventory", "Tu": "aperture"}
	for label_text in actions:
		var button: Button = _button(label_text, _on_action.bind(str(actions[label_text])))
		add_child(button)
		buttons[label_text] = button
		mobile_controls.append(button)
	for i in range(10):
		var skill: Button = _button("", _on_skill_pressed.bind(i))
		skill.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		skill.expand_icon = true
		skill.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		skill.tooltip_text = "%d · Chưa gán Cổ" % i
		var key_badge: Label = _label(str(i), 11)
		key_badge.position = Vector2(3, 1)
		key_badge.size = Vector2(16, 14)
		key_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_badge.add_theme_color_override("font_color", Color(0.95, 0.90, 0.72, 0.95))
		skill.add_child(key_badge)
		skill_key_labels.append(key_badge)
		var cd_badge: Label = _label("", 15)
		cd_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cd_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_badge.visible = false
		var cd_bg: StyleBoxFlat = StyleBoxFlat.new()
		cd_bg.bg_color = Color(0.02, 0.06, 0.08, 0.78)
		cd_bg.set_corner_radius_all(4)
		cd_badge.add_theme_stylebox_override("normal", cd_bg)
		cd_badge.add_theme_color_override("font_color", Color(1.0, 0.92, 0.65))
		skill.add_child(cd_badge)
		cd_badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		skill_cd_labels.append(cd_badge)
		add_child(skill)
		var marker := ColorRect.new()
		skill.add_child(marker)
		marker.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		marker.offset_left = 4
		marker.offset_right = -4
		marker.offset_top = -4
		marker.offset_bottom = -1
		marker.color = Color("8cffe0")
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marker.hide()
		_toggle_markers.append(marker)
		skill_buttons.append(skill)
		_slot_ids.append("")
	var menu: Button = _button("☰", _on_action.bind("settings"))
	add_child(menu)
	buttons["Menu"] = menu
	var map_button: Button = _button("Bản đồ [M]", toggle_world_map)
	map_button.add_theme_font_size_override("font_size", 14)
	add_child(map_button)
	buttons["Map"] = map_button
	var save_button: Button = _button("Lưu", _on_action.bind("save"))
	add_child(save_button)
	buttons["Save"] = save_button
	modal_backdrop = ColorRect.new()
	modal_backdrop.color = Color(0.005, 0.028, 0.036, 0.64)
	modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_backdrop.hide()
	add_child(modal_backdrop)
	modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal = PanelContainer.new()
	var modal_style := _panel_style(Color(0.027, 0.085, 0.096, 0.99))
	modal_style.set_content_margin_all(18)
	modal.add_theme_stylebox_override("panel", modal_style)
	modal.visible = false
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(modal)
	var scroll: ScrollContainer = ScrollContainer.new()
	modal_scroll = scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	modal.add_child(scroll)
	modal_body = VBoxContainer.new()
	modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_body.custom_minimum_size.x = 450.0 # updated by _layout_all after viewport is measured
	modal_body.add_theme_constant_override("separation", 10)
	scroll.add_child(modal_body)
	modal_title = _label("", 22)
	modal_title.add_theme_color_override("font_color", Color("f3d498"))
	modal_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var heading_row := HBoxContainer.new()
	heading_row.name = "Heading"
	modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading_row.add_child(modal_title)
	var close := _button("Đóng", close_modal)
	close.name = "Close"
	close.custom_minimum_size.x = 94
	heading_row.add_child(close)
	modal_body.add_child(heading_row)
	world_map = WorldMapScript.new()
	add_child(world_map)
	world_map.setup(game)
	world_map.visible = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and game != null:
		_layout_all()

func _layout_all() -> void:
	var w: float = get_viewport_rect().size.x
	var h: float = get_viewport_rect().size.y
	touch_mode = mode == "mobile" or (mode == "auto" and OS.has_feature("mobile"))
	header_panel.position = Vector2(14, 12)
	header_panel.size = Vector2(332, 140)
	flight.layout(Vector2(w, h))
	hero_portrait.position = header_panel.position + Vector2(8, 8)
	hero_portrait.size = Vector2(58, 62)
	for row in [player_name, header_left]:
		row.size = Vector2(header_panel.size.x - 82, 22)
	player_name.position = header_panel.position + Vector2(72, 10)
	header_left.position = header_panel.position + Vector2(72, 35)
	player_stats.position = header_panel.position + Vector2(12, 71)
	essence_stats.position = header_panel.position + Vector2(157, 71)
	player_stats.size = Vector2(133, 21)
	essence_stats.size = Vector2(163, 21)
	hp_bar.position = header_panel.position + Vector2(12, 95)
	hp_bar.size = Vector2(133, 11)
	essence_bar.position = header_panel.position + Vector2(157, 95)
	essence_bar.size = Vector2(163, 11)
	shield_label.position = header_panel.position + Vector2(12, 111)
	shield_label.size = Vector2(header_panel.size.x - 24, 21)
	minimap.position = Vector2(w - MiniMapController0212.WIDTH - 14.0, 12)
	minimap.size = Vector2(MiniMapController0212.WIDTH, MiniMapController0212.HEIGHT)
	zone_panel.position = Vector2(w - 246, 158)
	zone_panel.size = Vector2(232, 28)
	header_right.position = zone_panel.position + Vector2(8, 3)
	header_right.size = zone_panel.size - Vector2(16, 4)
	quest_panel.position = Vector2(w - 246, 234)
	quest_panel.size = Vector2(232, 132)
	quest_label.position = quest_panel.position + Vector2(12, 7)
	quest_label.size = Vector2(208, 42)
	quest_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	quest_goal.position = quest_panel.position + Vector2(12, 50)
	quest_goal.size = Vector2(208, 76)
	if hint_panel != null and hint_label != null:
		hint_panel.visible = not touch_mode and w >= 1040
		hint_label.visible = hint_panel.visible
		var hint_w: float = maxf(476.0, hint_label.get_minimum_size().x + 24.0)
		hint_w = minf(hint_w, maxf(320.0, w - 28.0))
		hint_panel.position = Vector2(14, h - 42)
		hint_panel.size = Vector2(hint_w, 30)
		hint_label.position = hint_panel.position + Vector2(10, 5)
		hint_label.size = hint_panel.size - Vector2(20, 6)
	var boss_w: float = minf(320.0, w * 0.28)
	var min_portrait_x: float = header_panel.position.x + header_panel.size.x + 10.0
	var boss_x: float = maxf((w - boss_w) * 0.5, min_portrait_x + 42.0)
	boss_portrait.position = Vector2(maxf(boss_x - 42.0, min_portrait_x), 10.0)
	boss_portrait.size = Vector2(36.0, 36.0)
	boss_label.position = Vector2(boss_x, 10.0)
	boss_label.size = Vector2(boss_w, 22.0)
	boss_bar.position = Vector2(boss_x, 34.0)
	boss_bar.size = Vector2(boss_w, 12.0)
	boss_cue.position = Vector2(boss_x - 42.0, 52)
	boss_cue.size = Vector2(boss_w + 42.0, 32)
	banner.position = Vector2(w * 0.30, 76.0)
	banner.size = Vector2(w * 0.40, 36.0)
	toast.position = Vector2(w * 0.18, h * 0.62)
	toast.size = Vector2(w * 0.64, 70)
	if touch_mode:
		bottom_panel.position = Vector2(w * 0.5 - 132.0, h - 125.0)
		bottom_panel.size = Vector2(264.0, 110.0)
	else:
		bottom_panel.position = Vector2(w - 504.0 - 14.0, h - 62.0)
		bottom_panel.size = Vector2(504.0, 52.0)
	combo_label.size = Vector2(240, 24)
	combo_label.position = bottom_panel.position + Vector2(bottom_panel.size.x * 0.5 - 120, -36)
	combo_bar.size = Vector2(184, 4)
	combo_bar.position = combo_label.position + Vector2(28, 25)
	joystick.position = Vector2(22, h - 195)
	joystick.size = Vector2(150, 150)
	var button_size: Vector2 = Vector2(62, 54)
	var action_names: Array[String] = ["Đấm", "Đá", "Nói", "Hút", "Cổ", "Tu"]
	for i in range(action_names.size()):
		var button: Button = buttons[action_names[i]]
		button.position = Vector2(w - 205 + float(i % 3) * 66, h - 210 + float(i / 3) * 59)
		button.size = button_size
	for item in mobile_controls:
		item.visible = touch_mode
	buttons["Menu"].position = Vector2(w - 246, 191)
	buttons["Menu"].size = Vector2(46, 36)
	buttons["Map"].position = Vector2(w - 194, 191)
	buttons["Map"].size = Vector2(116, 36)
	buttons["Save"].position = Vector2(w - 72, 191)
	buttons["Save"].size = Vector2(58, 36)
	var slot_w: float = 49 if not touch_mode else 48
	var slot_h: float = 40 if not touch_mode else 44
	for index in range(10):
		var x: float = 0.0
		var y: float = 0.0
		if touch_mode:
			x = w * 0.5 - slot_w * 2.5 + float(index % 5) * slot_w
			y = h - 106 + float(index / 5) * 45
		else:
			x = (w - 504.0 - 14.0 + 7.0) + float(index) * slot_w
			y = h - 56
		skill_buttons[index].position = Vector2(x, y)
		skill_buttons[index].size = Vector2(slot_w - 2, slot_h)
	_layout_modal()

func _layout_modal() -> void:
	# Modal-only relayout after content is built. Deliberately does not
	# recompute touch_mode or other HUD state the way _layout_all does.
	var w: float = get_viewport_rect().size.x
	var h: float = get_viewport_rect().size.y
	var modal_width: float = minf(w - 30.0, maxf(530.0, w * (0.82 if touch_mode or w < 1060 else 0.65)))
	# Fit the panel to its content instead of always covering 82% of the
	# screen: a 4-Gu bag or a short dialog otherwise sits in a huge void.
	var content_h: float = modal_body.get_combined_minimum_size().y + 44.0 if modal_body != null else h * 0.82
	var modal_height: float = clampf(content_h, 240.0, maxf(280.0, h * 0.88))
	modal.position = Vector2((w - modal_width) * 0.5, maxf(12.0, (h - modal_height) * 0.42))
	modal.size = Vector2(modal_width, modal_height)
	if modal_body != null:
		# Crucial: ScrollContainer children must have a real text width, otherwise
		# Vietnamese dialogue can wrap to a single character per line.
		modal_body.custom_minimum_size.x = modal_width - 60.0
	if dialog_text != null and is_instance_valid(dialog_text):
		dialog_text.custom_minimum_size.x = maxf(200.0, modal_width - 196.0)

func _update_boar_cue(boss) -> void:
	if not boss is Boar3D or game.dialog_open:
		boss_cue.hide()
		return
	var ink := Color("ffd889")
	match boss.state:
		"alert", "charge":
			var locked: bool = boss.lane_locked
			boss_cue.text = "HÚC  ·  Né ngang khỏi vệt đỏ" if locked else "Ngắm hướng  ·  Chờ vệt đỏ"
			if locked:
				ink = Color("ffaca0")
		"stomp":
			var bag: GuInventory021 = game.save_data.inventory
			var slot := bag.loadout.find("nguyet_quang")
			var cult: Cultivation021 = game.save_data.cultivation
			var ready: bool = slot >= 0 and float(bag.cooldown_until.get("nguyet_quang", 0)) <= game.elapsed
			ready = ready and game.stun_timer <= 0.0 and not cult.absorbing and cult.essence >= float(game.gu_system.database.nguyet_quang.mp)
			boss_cue.text = "GIẬM  ·  Ra khỏi vòng đỏ"
			if ready:
				boss_cue.text = "GIẬM  ·  Bắn Nguyệt Quang [%d] hoặc né" % slot
		"recover":
			if boss.stomp_broken:
				ink = Color("94f5eb")
				boss_cue.text = "ĐÃ NGẮT  ·  Áp sát đánh  %.1f s" % boss.recovery_time
			else:
				boss_cue.text = "Hở sườn  ·  Phản công"
		_:
			boss_cue.hide()
			return
	boss_cue.modulate = ink
	boss_cue.show()

func _process(delta: float) -> void:
	if game == null:
		return
	var cult: Cultivation021 = game.save_data.cultivation
	var qa_tag: String = " [QA]" if game.qa_mobility_session else ""
	player_name.text = "PHƯƠNG NGUYÊN%s" % qa_tag
	header_left.text = cult.label()
	player_stats.text = "Máu  %d/%d" % [game.save_data.hp, game.save_data.max_hp]
	essence_stats.text = "Chân nguyên  %.0f/%.0f" % [cult.essence, cult.max_essence()]
	player_stats.modulate = Color("ff837d") if game.save_data.hp <= game.save_data.max_hp * 0.25 else Color("ffc5c0")
	essence_stats.modulate = Color("ffca84") if cult.essence < cult.max_essence() * 0.15 else Color("9dffed")
	flight.refresh(touch_mode, delta)
	combo_bar.visible = game.melee_combo_timer > 0 and game.melee_combo_step > 0 and not game.dialog_open
	combo_label.visible = combo_bar.visible
	if combo_bar.visible:
		combo_bar.value = game.melee_combo_timer
		combo_label.text = "Tiếp chiêu   ·   %s   %.1f s" % ["Đấm phải" if game.melee_combo_step == 1 else "Đá", game.melee_combo_timer]
	var area_name: String = "Thanh Mao Sơn"
	if game.area != null and is_instance_valid(game.area):
		area_name = str(game.area.map_data.get("name", "Thanh Mao Sơn"))
	header_right.text = area_name
	hp_bar.max_value = float(game.save_data.max_hp)
	hp_bar.value = float(game.save_data.hp)
	essence_bar.max_value = maxf(1.0, cult.max_essence())
	essence_bar.value = cult.essence
	shield_label.text = "NGỌC BÌ  %.0f/%.0f HP  ·  %.1fs" % [game.gu_system.shield_hp, game.gu_system.shield_max_hp, game.gu_system.shield_time] if game.gu_system.shield_active else ("NGỌC BÌ · HỒI %.1fs" % game.gu_system.shield_cooldown if game.gu_system.shield_cooldown > 0 else "")
	for buff in ["strength", "speed"]:
		if game.gu_system.has_buff(buff):
			if not shield_label.text.is_empty():
				shield_label.text += "  ·  "
			shield_label.text += "%s %.1fs" % ["Lực" if buff == "strength" else "Tốc", game.gu_system.buffs[buff]]
	if shield_label.text.is_empty():
		if cult.absorbing:
			shield_label.text = "Hấp thu nguyên thạch  ·  %.1f s" % cult.absorb_timer
		elif cult.nurturing or (not game.dialog_open and Input.is_key_pressed(KEY_T) and cult.awakened):
			shield_label.text = "Ôn dưỡng  ·  %.1f%%" % cult.progress
		else:
			shield_label.text = "Tư chất Bính %.0f%%   ·   %d nguyên thạch" % [cult.aptitude, game.save_data.inventory.count("nguyen_thach")]
	if quest_label != null:
		var obj: Dictionary = StoryQuestsScript.current_objective(game.save_data)
		quest_label.text = str(obj.get("chapter", ""))
		quest_goal.text = str(obj.get("goal", ""))
	var boss = game.get_active_boss()
	boss_label.text = "%s  %d / %d HP" % [boss.display_title().to_upper(), int(boss.hp), int(boss.max_hp)] if boss != null else ""
	boss_bar.visible = boss != null
	boss_portrait.visible = boss != null
	_update_boar_cue(boss)
	if boss != null:
		var boss_id: String = ModelPortraitCatalog0222.enemy_id(boss.spec)
		if boss_portrait_id != boss_id:
			boss_portrait.texture = ModelPortraitCatalog0222.resource(boss_id)
			boss_portrait_id = boss_id
		boss_bar.max_value = maxf(1.0, boss.max_hp)
		boss_bar.value = boss.hp
	for i in range(10):
		var skill: Button = skill_buttons[i]
		var gu_id: String = game.save_data.inventory.loadout[i]
		var entry: Dictionary = game.gu_system.database.get(gu_id, {})
		var remaining: float = maxf(0.0, float(game.save_data.inventory.cooldown_until.get(gu_id, 0)) - game.elapsed)
		if gu_id == "ngoc_bi":
			remaining = maxf(remaining, game.gu_system.shield_cooldown)
		var toggled: bool = (game.mobility.active() and gu_id == game.mobility.gu_id()) or (gu_id == "ngoc_bi" and game.gu_system.shield_active)
		var active := toggled
		match entry.get("effect_key", ""):
			"speed_buff": active = game.gu_system.has_buff("speed")
			"blood_siphon": active = game.gu_system.has_buff("blood")
			"strength_buff": active = game.gu_system.has_buff("strength")
			"mark_and_detect": active = game.gu_system.scout_timer > 0
		_toggle_markers[i].visible = active
		if toggled:
			remaining = 0.0 # Manual landing or shield release is available even during cooldown.
		if _slot_ids[i] != gu_id:
			_slot_ids[i] = gu_id
			skill.icon = _gu_icon(entry)
			skill.tooltip_text = "%d · %s" % [i, str(entry.get("name", "Chưa gán Cổ"))]
		skill.self_modulate = Color("709294") if remaining > 0.0 else Color.WHITE
		var cd_badge: Label = skill_cd_labels[i]
		if gu_id == "huyet_khi" and active:
			cd_badge.text = "+%.1fs" % game.gu_system.buffs["blood"]
			cd_badge.visible = true
		elif remaining > 0.0:
			cd_badge.text = "%ds" % ceili(remaining) if remaining >= 10.0 else "%.1fs" % maxf(0.1, remaining)
			cd_badge.visible = true
		else:
			cd_badge.text = ""
			cd_badge.visible = false
	if toast_timer > 0:
		toast_timer -= delta
		if toast_timer <= 0:
			toast.text = ""
	if banner_timer > 0:
		banner_timer -= delta
		if banner_timer <= 0:
			banner.text = ""
	banner.visible = banner_timer > 0.0 and not boss_bar.visible
	if modal.visible and aperture_display != null and aperture_text != null:
		nurture_button.text = "Dừng ôn dưỡng" if cult.nurturing else "Bắt đầu ôn dưỡng"
		aperture_text.text = "%s  ·  Tư chất Bính 44%%\nChân nguyên %.1f / %.0f\nÔn dưỡng %.1f%%\nNguyên thạch: %d" % [cult.label(), cult.essence, cult.max_essence(), cult.progress, game.save_data.inventory.count("nguyen_thach")]

func _gu_icon(entry: Dictionary) -> Texture2D:
	var path := str(entry.get("icon", ""))
	return load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null

func show_message(message: String) -> void:
	# Defensive guard: a notification during initialization may arrive
	# before _make_ui() has created its labels.
	if toast == null or not is_instance_valid(toast):
		return
	toast.text = message
	# Keep action feedback legible above the panel that triggered it.
	toast.z_index = 1 if modal.visible else 0
	if modal.visible:
		# Keep feedback clear of the dialog options: below the panel when
		# there is room, otherwise above it.
		var below: float = modal.position.y + modal.size.y + 8.0
		toast.position.y = below if below + 72.0 <= get_viewport_rect().size.y else maxf(8.0, modal.position.y - 76.0)
	else:
		toast.position.y = get_viewport_rect().size.y * 0.62
	toast_timer = 3.0

func show_area(name: String) -> void:
	if banner == null or not is_instance_valid(banner):
		return
	banner.text = name
	banner_timer = 2.0

func _on_action(action_id: String) -> void:
	match action_id:
		"punch", "kick", "interact", "absorb": game.perform_action(action_id)
		"inventory": show_inventory()
		"aperture": show_aperture()
		"settings": show_settings()
		"save": game.save_now()

func _on_skill_pressed(slot: int) -> void:
	if modal.visible:
		if not inventory_open or selected_gu.is_empty():
			return
		var current: String = game.save_data.inventory.loadout[slot]
		if current != selected_gu and game.mobility.active() and current == game.mobility.gu_id():
			inventory_detail.text = "Hãy hạ cánh trước khi thay Cổ đang dùng để bay."
			return
		if current != selected_gu and game.gu_system.shield_active and current == "ngoc_bi":
			inventory_detail.text = "Hãy tắt Ngọc Bì trước khi thay Cổ ở ô này."
			return
		if game.save_data.inventory.equip(selected_gu, slot, game.gu_system.database):
			game.save_now(false)
			show_inventory(false)
		else:
			inventory_detail.text = "Cổ này không thể gán vào ô kỹ năng."
	elif not is_world_map_open():
		game.use_gu(slot)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if modal.visible and event.keycode >= KEY_0 and event.keycode <= KEY_9:
		_on_skill_pressed(event.keycode - KEY_0)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_M:
		if is_world_map_open() or (modal == null or not modal.visible):
			toggle_world_map()
			get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE and (is_world_map_open() or modal.visible):
		close_modal()
		get_viewport().set_input_as_handled()

func is_world_map_open() -> bool:
	return world_map != null and is_instance_valid(world_map) and world_map.visible

func toggle_world_map() -> void:
	if world_map == null or not is_instance_valid(world_map):
		return
	if world_map.visible:
		world_map.visible = false
		if game != null and (modal == null or not modal.visible):
			game.dialog_open = false
	else:
		if modal != null and modal.visible:
			close_modal()
		joystick._reset()
		flight._release()
		world_map.refresh_map()
		world_map.visible = true
		if game != null:
			game.dialog_open = true

func close_modal() -> void:
	if modal_scroll != null:
		modal_scroll.scroll_vertical = 0
	modal.visible = false
	modal_backdrop.hide()
	selected_gu = ""
	inventory_open = false
	inventory_detail = null
	if world_map != null and is_instance_valid(world_map):
		world_map.visible = false
	aperture_display = null
	aperture_text = null
	game.dialog_open = false

func _clear_modal(heading: String, include_close: bool = true) -> void:
	inventory_open = false
	inventory_detail = null
	selected_gu = ""
	joystick._reset()
	flight._release()
	toast_timer = 0.0
	toast.text = ""
	modal_backdrop.show()
	modal_scroll.scroll_vertical = 0
	for child in modal_body.get_children():
		if child != modal_title.get_parent():
			modal_body.remove_child(child)
			child.queue_free()
	modal_title.text = heading
	dialog_text = null
	dialog_portrait = null
	dialog_choices = null
	modal.visible = true
	aperture_display = null
	aperture_text = null
	game.dialog_open = true
	modal_title.get_parent().get_node("Close").visible = include_close

func show_inventory(reset_selection: bool = true) -> void:
	var selection := "" if reset_selection else selected_gu
	_clear_modal("TÚI CỔ")
	inventory_open = true
	selected_gu = selection
	var counts: Label = _label("Đá %d   ·   Thảo %d   ·   Cổ liệu %d   ·   Nanh %d   ·   Da %d   ·   Thịt %d" % [game.save_data.inventory.count("nguyen_thach"), game.save_data.inventory.count("linh_thao"), game.save_data.inventory.count("co_lieu"), game.save_data.inventory.count("nanh_soi"), game.save_data.inventory.count("da_thu"), game.save_data.inventory.count("thit_rung")], 16)
	counts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_body.add_child(counts)
	var boar_goods: Label = _label("Lợn rừng: Thịt %d  ·  Da %d  ·  Nanh %d" % [game.save_data.inventory.count("thit_lon_rung"), game.save_data.inventory.count("da_lon_rung"), game.save_data.inventory.count("nanh_lon_rung")], 15)
	boar_goods.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_body.add_child(boar_goods)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	modal_body.add_child(grid)
	var equipped_slot: Dictionary = {}
	for slot_idx in range(game.save_data.inventory.loadout.size()):
		var eq_id: String = str(game.save_data.inventory.loadout[slot_idx])
		if eq_id != "":
			equipped_slot[eq_id] = slot_idx
	for gu_id in game.save_data.inventory.owned_gu:
		var data: Dictionary = game.gu_system.database.get(gu_id, {})
		if data.is_empty():
			continue
		var badge: String = ""
		if str(data.get("kind", "")) == "passive":
			badge = " [Nội tại]"
		elif equipped_slot.has(gu_id):
			badge = " [%d]" % int(equipped_slot[gu_id])
		var button: Button = _button("%s\n%d chuyển%s" % [str(data.get("name", gu_id)), int(data.get("rank", 1)), badge], _select_gu.bind(gu_id))
		button.custom_minimum_size = Vector2(0, 58)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 14)
		button.add_theme_constant_override("icon_max_width", 38)
		button.expand_icon = true
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		button.icon = _gu_icon(data)
		if gu_id == selected_gu:
			_apply_active_button_style(button)
		grid.add_child(button)
	if selected_gu.is_empty():
		var hint := "Chọn một Cổ để xem công dụng và gán vào ô kỹ năng." if grid.get_child_count() > 0 else "Chưa sở hữu Cổ. Hãy đến Học đường làm lễ Khai Khiếu."
		modal_body.add_child(_label(hint, 15))
		_layout_modal.call_deferred()
		return
	var entry: Dictionary = game.gu_system.database.get(selected_gu, {})
	var detail := _label("%s  ·  %s" % [entry.get("name", ""), entry.get("description", "")], 15)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inventory_detail = detail
	modal_body.add_child(detail)
	if entry.get("kind") == "passive" or not entry.get("implemented", false):
		return
	detail.text += "\nTốn %s chân nguyên  ·  Hồi chiêu %s giây  ·  Chọn ô 0–9 để gán" % [entry.get("mp", 0), entry.get("cooldown", 0)]
	var slots := HBoxContainer.new()
	modal_body.add_child(slots)
	for i in range(10):
		var id: String = game.save_data.inventory.loadout[i]
		var item: Dictionary = game.gu_system.database.get(id, {})
		var slot := _button(str(i), _on_skill_pressed.bind(i))
		slot.expand_icon = true
		slot.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		slot.icon = _gu_icon(item)
		slot.tooltip_text = str(item.get("name", "Ô trống"))
		slot.custom_minimum_size.y = 46
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if id == selected_gu:
			_apply_active_button_style(slot)
		slots.add_child(slot)
	_reveal_slots.call_deferred(slots)
	_layout_modal.call_deferred()

func _reveal_slots(slots: HBoxContainer) -> void:
	# Key presses can replace the whole grid before the deferred layout runs.
	if is_instance_valid(slots) and modal_scroll.is_ancestor_of(slots):
		modal_scroll.ensure_control_visible(slots)

func _apply_active_button_style(button: Button) -> void:
	var active_style: StyleBoxFlat = StyleBoxFlat.new()
	active_style.bg_color = Color(0.08, 0.25, 0.22, 0.98)
	active_style.border_color = Color(0.92, 0.78, 0.36, 1.0)
	active_style.set_border_width_all(2)
	active_style.set_corner_radius_all(5)
	active_style.content_margin_left = 5
	active_style.content_margin_right = 5
	button.add_theme_stylebox_override("normal", active_style)
	var active_hover: StyleBoxFlat = active_style.duplicate() as StyleBoxFlat
	active_hover.bg_color = Color(0.11, 0.32, 0.28, 0.98)
	button.add_theme_stylebox_override("hover", active_hover)

func _select_gu(gu_id: String) -> void:
	selected_gu = gu_id
	show_inventory(false)

func show_aperture() -> void:
	_clear_modal("KHÔNG KHIẾU")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	modal_body.add_child(row)
	var diagram: Aperture021 = Aperture021.new()
	diagram.cultivation = game.save_data.cultivation
	diagram.custom_minimum_size = Vector2(310, 310)
	row.add_child(diagram)
	aperture_text = _label("", 18)
	aperture_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aperture_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aperture_text.add_theme_constant_override("line_spacing", 12)
	row.add_child(aperture_text)
	aperture_display = diagram
	var controls: HFlowContainer = HFlowContainer.new()
	controls.alignment = FlowContainer.ALIGNMENT_CENTER
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_theme_constant_override("h_separation", 8)
	controls.add_theme_constant_override("v_separation", 8)
	modal_body.add_child(controls)
	controls.add_child(_button("Hấp thu 1 nguyên thạch", _on_action.bind("absorb")))
	nurture_button = _button("Ôn dưỡng", game.toggle_nurturing)
	controls.add_child(nurture_button)
	controls.add_child(_button("Đột phá", game.try_breakthrough))
	if game.has_method("can_cultivate_in_aperture") and not game.can_cultivate_in_aperture():
		for button in controls.get_children():
			button.disabled = true
		var hint := _label("Hãy hạ cánh, chờ hết choáng và tránh xa địch để tu luyện.", 15)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.add_theme_color_override("font_color", Color("f3d498"))
		modal_body.add_child(hint)
	_layout_modal.call_deferred()

func _start_qa() -> void:
	close_modal()
	game.start_mobility_qa()

func show_settings() -> void:
	_clear_modal("CÀI ĐẶT ĐIỀU KHIỂN")
	for choice in ["auto", "pc", "mobile"]:
		var desc: String = {"auto": "Tự động", "pc": "PC: bàn phím", "mobile": "Mobile: cảm ứng"}[choice]
		var is_active: bool = choice == mode
		var mode_btn: Button = _button(("✓ " + desc) if is_active else desc, set_mode.bind(choice))
		if is_active:
			_apply_active_button_style(mode_btn)
		modal_body.add_child(mode_btn)
	modal_body.add_child(_button("Thư viện 11 model đã duyệt", show_model_gallery))
	modal_body.add_child(_button("F8 · QA thử Kiếm Độn / Cánh Dực / Hỏa Tiễn (không lưu)", _start_qa))
	var help_label: Label = _label("WASD: đi · Shift: chạy · J/L: quyền cước · E: tương tác\nK: Túi Cổ · C: Không Khiếu · R: hấp thu · T: ôn dưỡng\n0–9: kỹ năng · B: đột phá · M: bản đồ · P: lưu · O: cài đặt", 15)
	help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_body.add_child(help_label)
	_layout_modal.call_deferred()

func set_mode(choice: String) -> void:
	mode = choice
	game.save_data.control_mode = choice
	game.save_now()
	_layout_all()
	show_settings()

func show_dialog(person_name: String, lines: Array, options: Array, npc_info: Dictionary = {}) -> void:
	_dlg_title = person_name
	_dlg_line_list = lines.duplicate()
	_dlg_options = options.duplicate(true)
	_dlg_npc_info = npc_info.duplicate(true)
	_clear_modal(person_name, false)
	# Dedicated dialogue content area: fixed portrait width + word-wrapped rich text.
	# Do not put separate unrestricted Labels into a ScrollContainer's horizontal
	# layout: it may shrink them to one-character-wide columns.
	var content_row: HBoxContainer = HBoxContainer.new()
	content_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_row.add_theme_constant_override("separation", 16)
	modal_body.add_child(content_row)
	var portrait_column: VBoxContainer = VBoxContainer.new()
	portrait_column.custom_minimum_size = Vector2(106, 132)
	portrait_column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	content_row.add_child(portrait_column)
	var portrait: Texture2D = ModelPortraitCatalog0222.resource(ModelPortraitCatalog0222.npc_id(npc_info)) if not npc_info.is_empty() else null
	if portrait != null:
		var portrait_frame: PanelContainer = PanelContainer.new()
		portrait_frame.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var frame_style: StyleBoxFlat = StyleBoxFlat.new()
		frame_style.bg_color = Color(0.03, 0.10, 0.11, 0.96)
		frame_style.border_color = Color(0.69, 0.57, 0.33, 0.92)
		frame_style.set_border_width_all(2)
		frame_style.set_corner_radius_all(5)
		frame_style.content_margin_left = 4
		frame_style.content_margin_right = 4
		frame_style.content_margin_top = 4
		frame_style.content_margin_bottom = 4
		portrait_frame.add_theme_stylebox_override("panel", frame_style)
		dialog_portrait = _portrait_widget(portrait)
		dialog_portrait.custom_minimum_size = Vector2(96, 110)
		dialog_portrait.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		portrait_frame.add_child(dialog_portrait)
		portrait_column.add_child(portrait_frame)
	else:
		var insignia: Label = _label("◈", 35)
		portrait_column.add_child(insignia)
	var role_names: Dictionary = {"elder": "Gia lão học đường", "guard": "Hộ vệ sơn trại", "merchant": "Thương nhân", "herbalist": "Dược sư", "waiter": "Tiểu nhị", "smith": "Thợ rèn", "cultivator": "Cổ sư", "villager": "Tộc nhân"}
	var role_key: String = str(npc_info.get("role", "villager")).to_lower()
	var role_label: Label = _label(str(role_names.get(role_key, "Tộc nhân")), 13)
	role_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	role_label.custom_minimum_size.x = 104.0
	portrait_column.add_child(role_label)
	dialog_text = RichTextLabel.new()
	dialog_text.bbcode_enabled = false
	dialog_text.fit_content = true
	dialog_text.scroll_active = false # the outer scroll handles long dialogue
	dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialog_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dialog_text.custom_minimum_size = Vector2(maxf(220.0, modal.size.x - 195.0), 118.0)
	dialog_text.add_theme_font_size_override("normal_font_size", 18)
	dialog_text.add_theme_color_override("default_color", Color(0.96, 0.93, 0.86))
	dialog_text.text = "\n\n".join(_dialog_lines(lines))
	content_row.add_child(dialog_text)
	var separator: HSeparator = HSeparator.new()
	var sep_style: StyleBoxLine = StyleBoxLine.new()
	sep_style.color = Color(0.69, 0.57, 0.33, 0.45)
	sep_style.thickness = 1
	separator.add_theme_stylebox_override("separator", sep_style)
	modal_body.add_child(separator)
	dialog_choices = VBoxContainer.new()
	dialog_choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialog_choices.add_theme_constant_override("separation", 8)
	modal_body.add_child(dialog_choices)
	for option in options:
		var choice: Button = _button(str(option.get("label", "Tiếp tục")), _dialog_action.bind(str(option.get("id", "close"))))
		choice.custom_minimum_size.y = 42.0
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dialog_choices.add_child(choice)
	# Story dialogs already carry their own close option; do not duplicate it.
	var has_close: bool = false
	for option in options:
		if str(option.get("id", "")) == "close":
			has_close = true
	if not has_close:
		var dialog_close: Button = _button("Rời đi", close_modal)
		dialog_close.custom_minimum_size.y = 38.0
		dialog_choices.add_child(dialog_close)
	# Ensure that the dialogue still fits immediately after opening on mobile.
	_layout_all()
	_layout_modal.call_deferred()

func _dialog_lines(lines: Array) -> PackedStringArray:
	var texts: PackedStringArray = PackedStringArray()
	for line in lines:
		texts.append(str(line))
	return texts

func show_model_gallery() -> void:
	_clear_modal("THƯ VIỆN MODEL ĐÃ DUYỆT  ·  11 nhân vật / sinh vật")
	var note: Label = _label("v0.23: Phương Nguyên, 8 vai NPC và 4 loại thú có atlas world pixel riêng. Concept chỉ dùng cho chân dung. Hoạt ảnh còn cần duyệt mỹ thuật trong Godot.", 15)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_body.add_child(note)
	var gallery: GridContainer = GridContainer.new()
	gallery.columns = 2 if modal_body.custom_minimum_size.x < 520.0 else 3
	modal_body.add_child(gallery)
	for entry in ModelPortraitCatalog0222.all_entries():
		var model_id: String = str(entry.get("id", ""))
		var item: VBoxContainer = VBoxContainer.new()
		gallery.add_child(item)
		var portrait: Texture2D = ModelPortraitCatalog0222.resource(model_id)
		if portrait != null:
			var avatar: TextureRect = _portrait_widget(portrait)
			avatar.custom_minimum_size = Vector2(132, 123)
			item.add_child(avatar)
		var open_button: Button = _button(str(entry.get("name", model_id)), _show_model_sheet.bind(model_id))
		open_button.custom_minimum_size = Vector2(164, 40)
		open_button.clip_text = true
		open_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		item.add_child(open_button)

func _show_model_sheet(model_id: String) -> void:
	var info: Dictionary = ModelPortraitCatalog0222.entry_for(model_id)
	_clear_modal(str(info.get("name", model_id)))
	var source: Texture2D = ModelPortraitCatalog0222.resource(model_id, true)
	if source != null:
		var preview: TextureRect = _portrait_widget(source)
		var max_preview_w: float = maxf(200.0, minf(540.0, modal_body.custom_minimum_size.x - 8.0))
		preview.custom_minimum_size = Vector2(max_preview_w, 340.0)
		modal_body.add_child(preview)
	var disclaimer: Label = _label("Ảnh concept tham chiếu, KHÔNG phải sprite animation Godot 8 hướng đã kiểm chứng.", 15)
	disclaimer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_body.add_child(disclaimer)
	modal_body.add_child(_button("Trở lại 11 model", show_model_gallery))

func _dialog_action(action_id: String) -> void:
	# Repeatable transactions (shop, craft, rest, rumor) keep the dialog
	# open so buying several items does not mean re-talking every time.
	const REPEATABLE: Array[String] = ["buy_herb", "buy_gu_material", "buy_hoa_tien", "buy_thao_moc", "buy_kiem_don", "buy_canh_duc", "sell_beast_parts", "refine_stones", "rest", "rumor", "shrine_meditate", "outpost_heal", "outpost_rest"]
	if action_id in REPEATABLE and modal.visible:
		game.apply_dialog_choice(action_id)
		var feedback: String = toast.text
		var options: Array = _dlg_options
		for option in _dlg_options:
			if str(option.get("id", "")) in ["buy_hoa_tien", "buy_kiem_don", "buy_canh_duc"]:
				options = game._shop_dialog_options()
				break
		var lines: Array = [feedback] if action_id == "rumor" and feedback != "" else _dlg_line_list
		show_dialog(_dlg_title, lines, options, _dlg_npc_info)
		if feedback != "" and action_id != "rumor":
			show_message(feedback)
		return
	close_modal()
	game.apply_dialog_choice(action_id)
