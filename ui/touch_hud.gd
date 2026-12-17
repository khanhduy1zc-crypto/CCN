extends Control
class_name TouchHud021

const StoryQuestsScript: GDScript = preload("res://modules/story_quests.gd")
const WorldMapScript: GDScript = preload("res://ui/world_map_overlay.gd")

var game
var joystick: Joystick021
var mobile_controls: Array[Control] = []
var buttons: Dictionary = {}
var skill_buttons: Array[Button] = []
var skill_key_labels: Array[Label] = []
var skill_cd_labels: Array[Label] = []
var header_left: Label
var header_right: Label
var boss_label: Label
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

func setup(main: Node) -> void:
	game = main
	set_anchors_preset(Control.PRESET_FULL_RECT)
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
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", Color(0.96, 0.93, 0.85))
	node.add_theme_color_override("font_outline_color", Color(0.02, 0.07, 0.08, 0.9))
	node.add_theme_constant_override("outline_size", 2)
	return node

func _button(text: String, call: Callable) -> Button:
	var node: Button = Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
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
	quest_panel = _panel( )
	hint_panel = _panel()
	header_left = _label("", 14)
	header_right = _label("", 13)
	header_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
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
	banner = _label("", 22)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast = _label("", 17)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for node in [header_left, header_right, boss_label, banner, toast]:
		add_child(node)
	hp_bar = _meter(Color("c96560"))
	essence_bar = _meter(Color("58c6ab"))
	shield_label = _label("", 12)
	shield_label.clip_text = true
	shield_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(shield_label)
	quest_label = _label("", 13)
	quest_label.add_theme_color_override("font_color", Color(0.84, 0.94, 0.84))
	quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_label.clip_text = true
	quest_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(quest_label)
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
		skill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var key_badge: Label = _label(str(i), 10)
		key_badge.position = Vector2(3, 1)
		key_badge.size = Vector2(16, 14)
		key_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_badge.add_theme_color_override("font_color", Color(0.95, 0.90, 0.72, 0.95))
		skill.add_child(key_badge)
		skill_key_labels.append(key_badge)
		var cd_badge: Label = _label("", 12)
		cd_badge.set_anchors_preset(Control.PRESET_FULL_RECT)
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
		skill_cd_labels.append(cd_badge)
		add_child(skill)
		skill_buttons.append(skill)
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
	modal = PanelContainer.new()
	modal.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.10, 0.12, 0.98)))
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
	modal_body.add_theme_constant_override("separation", 13)
	scroll.add_child(modal_body)
	modal_title = _label("", 22)
	modal_body.add_child(modal_title)
	var close_button: Button = _button("Đóng", close_modal)
	modal_body.add_child(close_button)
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
	header_panel.size = Vector2(minf(316.0, w * 0.30), 114)
	hero_portrait.position = header_panel.position + Vector2(8, 8)
	hero_portrait.size = Vector2(58, 62)
	header_left.position = header_panel.position + Vector2(72, 6)
	header_left.size = Vector2(header_panel.size.x - 80, 62)
	hp_bar.position = header_panel.position + Vector2(12, 74)
	hp_bar.size = Vector2(header_panel.size.x - 24.0, 9)
	essence_bar.position = header_panel.position + Vector2(12, 87)
	essence_bar.size = Vector2(header_panel.size.x - 24.0, 9)
	shield_label.position = header_panel.position + Vector2(12, 97)
	shield_label.size = Vector2(header_panel.size.x - 24, 16)
	minimap.position = Vector2(w - MiniMapController0212.WIDTH - 14.0, 12)
	minimap.size = Vector2(MiniMapController0212.WIDTH, MiniMapController0212.HEIGHT)
	zone_panel.position = Vector2(w - 246, 156)
	zone_panel.size = Vector2(232, 30)
	header_right.position = zone_panel.position + Vector2(8, 3)
	header_right.size = zone_panel.size - Vector2(16, 4)
	if quest_panel != null:
		quest_panel.position = Vector2(w - 246, 228)
		quest_panel.size = Vector2(232, 94)
	if quest_label != null:
		quest_label.position = Vector2(w - 236, 234)
		quest_label.size = Vector2(212, 82)
	if hint_panel != null and hint_label != null:
		hint_panel.visible = not touch_mode
		hint_label.visible = not touch_mode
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
	banner.position = Vector2(w * 0.30, 76.0)
	banner.size = Vector2(w * 0.40, 36.0)
	toast.position = Vector2(w * 0.24, h * 0.67)
	toast.size = Vector2(w * 0.52, 44)
	if touch_mode:
		bottom_panel.position = Vector2(w * 0.5 - 132.0, h - 125.0)
		bottom_panel.size = Vector2(264.0, 110.0)
	else:
		bottom_panel.position = Vector2(w - 504.0 - 14.0, h - 62.0)
		bottom_panel.size = Vector2(504.0, 52.0)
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
	buttons["Menu"].position = Vector2(w - 232, 190)
	buttons["Menu"].size = Vector2(40, 32)
	buttons["Map"].position = Vector2(w - 188, 190)
	buttons["Map"].size = Vector2(115, 32)
	buttons["Save"].position = Vector2(w - 69, 190)
	buttons["Save"].size = Vector2(50, 32)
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
	var modal_width: float = minf(w - 30.0, maxf(530.0, w * (0.82 if touch_mode or w < 1060 else 0.65)))
	modal.position = Vector2((w - modal_width) * 0.5, maxf(12.0, h * 0.09))
	modal.size = Vector2(modal_width, maxf(280.0, h * 0.82))
	if modal_body != null:
		# Crucial: ScrollContainer children must have a real text width, otherwise
		# Vietnamese dialogue can wrap to a single character per line.
		modal_body.custom_minimum_size.x = modal_width - 46.0
	if dialog_text != null and is_instance_valid(dialog_text):
		dialog_text.custom_minimum_size.x = maxf(200.0, modal_width - 196.0)

func _process(delta: float) -> void:
	if game == null:
		return
	var cult: Cultivation021 = game.save_data.cultivation
	var qa_tag: String = " [QA]" if game.qa_mobility_session else ""
	header_left.text = "PHƯƠNG NGUYÊN%s  ·  %s\nTư chất Bính 44%%  ✧  %d nguyên thạch\nHP %d/%d    Chân nguyên %.0f/%.0f" % [qa_tag, cult.label(), game.save_data.inventory.count("nguyen_thach"), game.save_data.hp, game.save_data.max_hp, cult.essence, cult.max_essence()]
	var area_name: String = "Thanh Mao Sơn"
	if game.area != null and is_instance_valid(game.area):
		area_name = str(game.area.map_data.get("name", "Thanh Mao Sơn"))
	header_right.text = area_name
	hp_bar.max_value = float(game.save_data.max_hp)
	hp_bar.value = float(game.save_data.hp)
	essence_bar.max_value = maxf(1.0, cult.max_essence())
	essence_bar.value = cult.essence
	shield_label.text = "NGỌC BÌ  %.0f/%.0f HP  ·  %.1fs" % [game.gu_system.shield_hp, game.gu_system.shield_max_hp, game.gu_system.shield_time] if game.gu_system.shield_active else ("NGỌC BÌ · HỒI %.1fs" % game.gu_system.shield_cooldown if game.gu_system.shield_cooldown > 0 else "")
	if game.mobility.active():
		shield_label.text += ("✦ " if shield_label.text == "" else " · ✦ ") + "%s · %.2f/s · BẤM LẠI TẮT" % ["KIẾM ĐỘN" if game.mobility.mode == "sword" else "CỐT DỰC", game.mobility.flight_upkeep]
	if quest_label != null:
		var obj: Dictionary = StoryQuestsScript.current_objective(game.save_data)
		quest_label.text = "NHIỆM VỤ · %s\n• %s" % [str(obj.get("chapter", "")), str(obj.get("goal", ""))]
	var boss = game.get_active_boss()
	boss_label.text = "%s  %d / %d HP" % [boss.display_title().to_upper(), int(boss.hp), int(boss.max_hp)] if boss != null else ""
	boss_bar.visible = boss != null
	boss_portrait.visible = boss != null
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
		var has_icon: bool = entry.has("icon") and ResourceLoader.exists(str(entry["icon"]))
		if has_icon:
			skill.icon = load(str(entry["icon"]))
			skill.text = ""
		else:
			skill.icon = null
			skill.text = ""
		skill.tooltip_text = "%d · %s" % [i, str(entry.get("name", "Chưa gán Cổ"))]
		skill.disabled = false
		skill.modulate = Color(1.0, 1.0, 1.0, 1.0) if remaining <= 0 else Color(0.68, 0.75, 0.79, 0.98)
		var cd_badge: Label = skill_cd_labels[i]
		if remaining > 0.0:
			cd_badge.text = "%.1fs" % remaining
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
		aperture_text.text = "%s  ·  Tư chất Bính 44%%\nChân nguyên %.1f / %.0f\nÔn dưỡng %.1f%%\nNguyên thạch: %d" % [cult.label(), cult.essence, cult.max_essence(), cult.progress, game.save_data.inventory.count("nguyen_thach")]

func show_message(message: String) -> void:
	# Defensive guard: a notification during initialization may arrive
	# before _make_ui() has created its labels.
	if toast == null or not is_instance_valid(toast):
		return
	toast.text = message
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
	if modal.visible and selected_gu != "":
		if game.save_data.inventory.equip(selected_gu, slot, game.gu_system.database):
			show_message("Đã gán Cổ vào ô %d" % slot)
			game.save_now()
			show_inventory()
		else:
			show_message("Không thể gán Cổ này")
	else:
		game.use_gu(slot)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_M:
		if is_world_map_open() or (modal == null or not modal.visible):
			toggle_world_map()
			get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE and is_world_map_open():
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
		world_map.refresh_map()
		world_map.visible = true
		if game != null:
			game.dialog_open = true

func close_modal() -> void:
	if modal_scroll != null:
		modal_scroll.scroll_vertical = 0
	modal.visible = false
	if world_map != null and is_instance_valid(world_map):
		world_map.visible = false
	aperture_display = null
	aperture_text = null
	game.dialog_open = false

func _clear_modal(heading: String, include_close: bool = true) -> void:
	for child in modal_body.get_children():
		if child != modal_title:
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
	if include_close:
		var close: Button = _button("✕ Đóng", close_modal)
		modal_body.add_child(close)

func show_inventory(reset_selection: bool = true) -> void:
	if reset_selection:
		selected_gu = ""
	_clear_modal("TÚI CỔ  ·  Chạm Cổ rồi chọn phím 0–9")
	var counts: Label = _label("Đá %d   ·   Thảo %d   ·   Cổ liệu %d   ·   Nanh %d   ·   Da %d   ·   Thịt %d" % [game.save_data.inventory.count("nguyen_thach"), game.save_data.inventory.count("linh_thao"), game.save_data.inventory.count("co_lieu"), game.save_data.inventory.count("nanh_soi"), game.save_data.inventory.count("da_thu"), game.save_data.inventory.count("thit_rung")], 16)
	counts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_body.add_child(counts)
	var boar_goods: Label = _label("Lợn rừng: Thịt %d  ·  Da %d  ·  Nanh %d" % [game.save_data.inventory.count("thit_lon_rung"), game.save_data.inventory.count("da_lon_rung"), game.save_data.inventory.count("nanh_lon_rung")], 15)
	boar_goods.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_body.add_child(boar_goods)
	var grid: GridContainer = GridContainer.new()
	grid.columns = clampi(int((modal_body.custom_minimum_size.x + 8.0) / 118.0), 3, 5)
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
		var button: Button = _button("%s\n%s chuyển%s" % [str(data.get("name", gu_id)), str(data.get("rank", 1)), badge], _select_gu.bind(gu_id))
		button.custom_minimum_size = Vector2(108, 65)
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if gu_id == selected_gu:
			_apply_active_button_style(button)
		if ResourceLoader.exists(str(data.get("icon", ""))):
			button.icon = load(str(data["icon"]))
		grid.add_child(button)
	var note: Label = _label("Chỉ Cổ có công năng đã triển khai mới gán được. Cổ chưa hoàn thiện có nhãn riêng trong dữ liệu.", 15)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_body.add_child(note)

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
	var data: Dictionary = game.gu_system.database.get(gu_id, {})
	show_inventory(false)
	show_message("Đã chọn %s — bấm ô hotbar bên dưới" % str(data.get("name", gu_id)))

func show_aperture() -> void:
	_clear_modal("KHÔNG KHIẾU  ·  Ôn dưỡng không phải EXP")
	var info: Label = _label("", 17)
	modal_body.add_child(info)
	aperture_text = info
	var diagram: Aperture021 = Aperture021.new()
	diagram.cultivation = game.save_data.cultivation
	diagram.custom_minimum_size = Vector2(200, 205)
	modal_body.add_child(diagram)
	aperture_display = diagram
	var controls: HFlowContainer = HFlowContainer.new()
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_theme_constant_override("h_separation", 8)
	controls.add_theme_constant_override("v_separation", 8)
	modal_body.add_child(controls)
	controls.add_child(_button("Hấp thu 1 nguyên thạch", _on_action.bind("absorb")))
	controls.add_child(_button("Ôn dưỡng Bật/Tắt", game.toggle_nurturing))
	controls.add_child(_button("Đột phá", game.try_breakthrough))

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
	modal_body.add_child(_button("F8 · QA thử Kiếm Độn / Cánh Dực / Hỏa Tiễn (không lưu)", game.start_mobility_qa))
	var help_label: Label = _label("WASD: đi · Shift: chạy · J/L: quyền cước · E: tương tác\nK: Túi Cổ · C: Không Khiếu · R: hấp thu · T: ôn dưỡng\n0–9: kỹ năng · P: lưu · O: cài đặt", 15)
	help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_body.add_child(help_label)

func set_mode(choice: String) -> void:
	mode = choice
	game.save_data.control_mode = choice
	game.save_now()
	_layout_all()
	show_settings()

func show_dialog(person_name: String, lines: Array, options: Array, npc_info: Dictionary = {}) -> void:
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
	var role_label: Label = _label(str(npc_info.get("role", "Tộc nhân")), 13)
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
	var dialog_close: Button = _button("Rời đi", close_modal)
	dialog_close.custom_minimum_size.y = 38.0
	dialog_choices.add_child(dialog_close)
	# Ensure that the dialogue still fits immediately after opening on mobile.
	_layout_all()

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
	close_modal()
	game.apply_dialog_choice(action_id)
