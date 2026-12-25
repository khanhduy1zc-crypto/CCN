extends Control
class_name TouchHud021

const StoryQuestsScript: GDScript = preload("res://modules/story_quests.gd")

var game
var joystick: Joystick021
var mobile_controls: Array[Control] = []
var buttons: Dictionary = {}
var skill_buttons: Array[Button] = []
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
var header_panel: Panel
var bottom_panel: Panel
var zone_panel: Panel
var hp_bar: ProgressBar
var boss_bar: ProgressBar
var essence_bar: ProgressBar
var shield_label: Label
var hero_portrait: TextureRect
var header_frame: TextureRect
var quest_panel: Panel
var minimap_frame: TextureRect
var realm_label: Label
var hp_text: Label
var essence_text: Label
var aptitude_label: Label
var boss_portrait: TextureRect
var boss_portrait_id: String = ""
var toast_panel: Panel
var banner_panel: Panel
var skill_key_labels: Array[Label] = []
var skill_cd_shades: Array[Panel] = []
var skill_cd_seen: Array[float] = []
var _tex_cache: Dictionary = {}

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

func _tex_style(path: String, margin: float) -> StyleBox:
	# Ornate jade/gold 9-slice frames (tools/make_ui_frames.py). Falls back to
	# the flat style on text-only checkouts where the PNGs are absent.
	if not FileAccess.file_exists(path):
		return _panel_style()
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path)
	var style: StyleBoxTexture = StyleBoxTexture.new()
	style.texture = _tex_cache[path]
	style.texture_margin_left = margin
	style.texture_margin_right = margin
	style.texture_margin_top = margin
	style.texture_margin_bottom = margin
	style.content_margin_left = margin * 0.55
	style.content_margin_right = margin * 0.55
	style.content_margin_top = margin * 0.45
	style.content_margin_bottom = margin * 0.45
	return style

func _panel() -> Panel:
	var panel: Panel = Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(panel)
	return panel

func _ui_texture(path: String) -> Texture2D:
	# Binary UI art is optional on the text-only GitHub branch; callers fall
	# back to the procedural StyleBoxFlat look when a PNG is absent.
	if FileAccess.file_exists(path) and ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

func _ornate_panel_style(wide: bool = false) -> StyleBox:
	var texture: Texture2D = _ui_texture(
		"res://assets/ui/panel_frame_wide.png" if wide else "res://assets/ui/panel_frame.png")
	if texture == null:
		return _panel_style()
	var style: StyleBoxTexture = StyleBoxTexture.new()
	style.texture = texture
	style.texture_margin_left = 64.0 if wide else 56.0
	style.texture_margin_right = 64.0 if wide else 56.0
	style.texture_margin_top = 20.0 if wide else 56.0
	style.texture_margin_bottom = 20.0 if wide else 56.0
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	return style

func _subpanel_style() -> StyleBox:
	var texture: Texture2D = _ui_texture("res://assets/ui/subpanel_frame.png")
	if texture == null:
		return _panel_style()
	var style: StyleBoxTexture = StyleBoxTexture.new()
	style.texture = texture
	return style

func _bar_style(path: String, fallback: Color) -> StyleBox:
	var texture: Texture2D = _ui_texture(path)
	if texture == null:
		var flat: StyleBoxFlat = StyleBoxFlat.new()
		flat.bg_color = fallback
		flat.set_corner_radius_all(3)
		return flat
	var style: StyleBoxTexture = StyleBoxTexture.new()
	style.texture = texture
	style.texture_margin_left = 28.0
	style.texture_margin_right = 28.0
	style.texture_margin_top = 6.0
	style.texture_margin_bottom = 6.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	return style

func _meter(fill: Color, fill_path: String = "") -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.add_theme_stylebox_override("background",
		_bar_style("res://assets/ui/bar_track.png", Color(0.07, 0.15, 0.17)))
	bar.add_theme_stylebox_override("fill", _bar_style(fill_path, fill))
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
	node.add_theme_stylebox_override("normal", _tex_style("res://assets/ui/button_normal.png", 22.0))
	node.add_theme_stylebox_override("hover", _tex_style("res://assets/ui/button_hover.png", 22.0))
	node.add_theme_stylebox_override("pressed", _tex_style("res://assets/ui/button_pressed.png", 22.0))
	node.add_theme_stylebox_override("focus", _tex_style("res://assets/ui/button_hover.png", 22.0))
	node.add_theme_color_override("font_color", Color("f0e2ba"))
	node.add_theme_color_override("font_hover_color", Color("fff3d0"))
	node.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	node.add_theme_constant_override("shadow_offset_x", 1)
	node.add_theme_constant_override("shadow_offset_y", 1)
	node.add_theme_font_size_override("font_size", 16)
	return node

func _portrait_widget(source: Texture2D) -> TextureRect:
	var image: TextureRect = TextureRect.new()
	image.texture = source
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return image

func _make_ui() -> void:
	header_panel = _panel()
	quest_panel = _panel()
	quest_panel.add_theme_stylebox_override("panel", _subpanel_style())
	bottom_panel = _panel()
	bottom_panel.add_theme_stylebox_override("panel", _tex_style("res://assets/ui/frame_panel.png", 30.0))
	zone_panel = _panel()
	zone_panel.add_theme_stylebox_override("panel", _tex_style("res://assets/ui/button_normal.png", 22.0))
	toast_panel = _panel()
	toast_panel.add_theme_stylebox_override("panel", _tex_style("res://assets/ui/toast_frame.png", 30.0))
	toast_panel.visible = false
	banner_panel = _panel()
	banner_panel.add_theme_stylebox_override("panel", _tex_style("res://assets/ui/toast_frame.png", 30.0))
	banner_panel.visible = false
	header_left = _label("PHƯƠNG NGUYÊN", 21)
	header_left.add_theme_color_override("font_color", Color("f3d98b"))
	realm_label = _label("", 14)
	realm_label.add_theme_color_override("font_color", Color("9fe8cf"))
	hp_text = _label("", 13)
	hp_text.add_theme_color_override("font_color", Color("ffb4a2"))
	essence_text = _label("", 13)
	essence_text.add_theme_color_override("font_color", Color("a5f2dc"))
	aptitude_label = _label("", 12)
	aptitude_label.add_theme_color_override("font_color", Color("e9dcb8"))
	header_right = _label("", 11)
	header_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var portrait_texture: Texture2D = _ui_texture("res://assets/ui/hero_portrait_hud.png")
	if portrait_texture == null:
		portrait_texture = ModelPortraitCatalog0222.resource(ModelPortraitCatalog0222.PLAYER_ID)
	hero_portrait = _portrait_widget(portrait_texture)
	hero_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hero_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	hero_portrait.clip_contents = true
	hero_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hero_portrait)
	header_frame = TextureRect.new()
	header_frame.texture = _ui_texture("res://assets/ui/character_frame.png")
	header_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	header_frame.stretch_mode = TextureRect.STRETCH_SCALE
	header_frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	header_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(header_frame)
	boss_portrait = _portrait_widget(null)
	boss_portrait.visible = false
	boss_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(boss_portrait)
	boss_label = _label("", 18)
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner = _label("", 28)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast = _label("", 17)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for node in [header_left, realm_label, hp_text, essence_text, aptitude_label,
			header_right, boss_label, banner, toast]:
		add_child(node)
	hp_bar = _meter(Color("c96560"), "res://assets/ui/bar_fill_hp.png")
	essence_bar = _meter(Color("58c6ab"), "res://assets/ui/bar_fill_essence.png")
	shield_label = _label("", 12)
	shield_label.add_theme_color_override("font_color", Color("bfe9ff"))
	add_child(shield_label)
	quest_label = _label("", 13)
	quest_label.add_theme_color_override("font_color", Color(0.76, 0.94, 0.82))
	quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(quest_label)
	boss_bar = _meter(Color("d9a76a"))
	boss_bar.visible = false
	var boss_bg: StyleBoxFlat = StyleBoxFlat.new()
	boss_bg.bg_color = Color(0.05, 0.08, 0.09, 0.92)
	boss_bg.border_color = Color("c9a45c")
	boss_bg.set_border_width_all(1)
	boss_bg.set_corner_radius_all(6)
	boss_bg.shadow_color = Color(0, 0, 0, 0.45)
	boss_bg.shadow_size = 4
	boss_bar.add_theme_stylebox_override("background", boss_bg)
	var boss_fill: StyleBoxFlat = StyleBoxFlat.new()
	boss_fill.bg_color = Color("e0a458")
	boss_fill.set_corner_radius_all(6)
	boss_bar.add_theme_stylebox_override("fill", boss_fill)
	minimap = MiniMapController0212.new()
	add_child(minimap)
	minimap.setup(game)
	minimap_frame = TextureRect.new()
	minimap_frame.texture = _ui_texture("res://assets/ui/minimap_frame.png")
	minimap_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	minimap_frame.stretch_mode = TextureRect.STRETCH_SCALE
	minimap_frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	minimap_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(minimap_frame)
	joystick = Joystick021.new()
	add_child(joystick)
	mobile_controls.append(joystick)
	var actions: Dictionary = {"Đấm": "punch", "Đá": "kick", "Nói": "interact", "Hút": "absorb", "Cổ": "inventory", "Tu": "aperture"}
	for label_text in actions:
		var button: Button = _button(label_text, _on_action.bind(str(actions[label_text])))
		add_child(button)
		buttons[label_text] = button
		mobile_controls.append(button)
	for i in range(9):
		var skill: Button = _button("", _on_skill_pressed.bind(i + 1))
		skill.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		skill.expand_icon = true
		skill.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		for state in ["normal", "hover", "pressed", "focus"]:
			skill.add_theme_stylebox_override(state, _tex_style("res://assets/ui/slot_frame.png", 16.0))
		skill.add_theme_font_size_override("font_size", 15)
		add_child(skill)
		skill_buttons.append(skill)
		var shade: Panel = Panel.new()
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var shade_style: StyleBoxFlat = StyleBoxFlat.new()
		shade_style.bg_color = Color(0.02, 0.05, 0.06, 0.72)
		shade_style.set_corner_radius_all(8)
		shade.add_theme_stylebox_override("panel", shade_style)
		shade.visible = false
		skill.add_child(shade)
		skill_cd_shades.append(shade)
		skill_cd_seen.append(0.0)
		var key_label: Label = _label(str(i + 1), 12)
		key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_label.position = Vector2(5, 2)
		key_label.add_theme_color_override("font_color", Color("f4e3ae"))
		skill.add_child(key_label)
		skill_key_labels.append(key_label)
	var menu: Button = _button("☰", _on_action.bind("settings"))
	add_child(menu)
	buttons["Menu"] = menu
	var save_button: Button = _button("Lưu", _on_action.bind("save"))
	add_child(save_button)
	buttons["Save"] = save_button
	modal = PanelContainer.new()
	modal.add_theme_stylebox_override("panel", _tex_style("res://assets/ui/frame_modal.png", 34.0))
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

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and game != null:
		_layout_all()

func _layout_all() -> void:
	var w: float = get_viewport_rect().size.x
	var h: float = get_viewport_rect().size.y
	touch_mode = mode == "mobile" or (mode == "auto" and OS.has_feature("mobile"))
	# Character frame design space is 392x184 (see tools/build_ui_character_frame.py);
	# scale the whole composition down on narrow viewports.
	var frame_w: float = minf(392.0, w * 0.40)
	var s: float = frame_w / 392.0
	header_panel.position = Vector2(14, 12)
	header_panel.size = Vector2(frame_w, 184.0 * s)
	header_panel.visible = header_frame.texture == null
	header_frame.position = header_panel.position
	header_frame.size = header_panel.size
	hero_portrait.position = header_panel.position + Vector2(16, 16) * s
	hero_portrait.size = Vector2(104, 152) * s
	header_left.position = header_panel.position + Vector2(136, 12) * s
	header_left.size = Vector2(220, 28) * s
	realm_label.position = header_panel.position + Vector2(136, 40) * s
	realm_label.size = Vector2(220, 20) * s
	hp_text.position = header_panel.position + Vector2(136, 70) * s
	hp_text.size = Vector2(232, 18) * s
	hp_bar.position = header_panel.position + Vector2(136, 88) * s
	hp_bar.size = Vector2(232, 15) * s
	essence_text.position = header_panel.position + Vector2(136, 108) * s
	essence_text.size = Vector2(232, 18) * s
	essence_bar.position = header_panel.position + Vector2(136, 126) * s
	essence_bar.size = Vector2(232, 15) * s
	aptitude_label.position = header_panel.position + Vector2(136, 148) * s
	aptitude_label.size = Vector2(240, 20) * s
	quest_panel.position = Vector2(14, header_panel.position.y + header_panel.size.y + 8.0)
	quest_panel.size = Vector2(frame_w, 88)
	if quest_label != null:
		quest_label.position = quest_panel.position + Vector2(46, 10)
		quest_label.size = Vector2(frame_w - 68, 20)
	shield_label.position = quest_panel.position + Vector2(46, 60)
	shield_label.size = Vector2(frame_w - 68, 20)
	minimap.position = Vector2(w - MiniMapController0212.WIDTH - 14.0, 14)
	minimap.size = Vector2(MiniMapController0212.WIDTH, MiniMapController0212.HEIGHT)
	minimap_frame.position = minimap.position
	minimap_frame.size = minimap.size
	zone_panel.position = Vector2(w - 248, 160)
	zone_panel.size = Vector2(234, 34)
	header_right.position = zone_panel.position + Vector2(14, 7)
	header_right.size = zone_panel.size - Vector2(28, 7)
	boss_portrait.position = Vector2(w * 0.38 - 41, 14)
	boss_portrait.size = Vector2(38, 45)
	boss_label.position = Vector2(w * 0.38, 18)
	boss_label.size = Vector2(w * 0.30, 35)
	boss_bar.position = Vector2(w * 0.39, 54)
	boss_bar.size = Vector2(w * 0.28, 12)
	banner.position = Vector2(w * 0.33, h * 0.15)
	banner.size = Vector2(w * 0.34, 48)
	if banner_panel != null:
		banner_panel.position = banner.position - Vector2(26, 8)
		banner_panel.size = banner.size + Vector2(52, 16)
	toast.position = Vector2(w * 0.24, h * 0.67)
	toast.size = Vector2(w * 0.52, 44)
	if toast_panel != null:
		toast_panel.position = toast.position - Vector2(22, 6)
		toast_panel.size = toast.size + Vector2(44, 12)
	bottom_panel.position = Vector2(w * 0.5 - (132.0 if touch_mode else 250.0), h - (125.0 if touch_mode else 79.0))
	bottom_panel.size = Vector2(264.0 if touch_mode else 500.0, 110.0 if touch_mode else 69.0)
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
	buttons["Menu"].position = Vector2(w - 119, 199)
	buttons["Menu"].size = Vector2(46, 32)
	buttons["Save"].position = Vector2(w - 69, 199)
	buttons["Save"].size = Vector2(50, 32)
	var slot_w: float = 52 if not touch_mode else 48
	var slot_h: float = 44
	for index in range(9):
		var x: float = 0.0
		var y: float = 0.0
		if touch_mode:
			x = w * 0.5 - slot_w * 2.5 + float(index % 5) * slot_w
			y = h - 106 + float(index / 5) * 45
		else:
			x = w * 0.5 - slot_w * 4.5 + float(index) * slot_w
			y = h - 62
		skill_buttons[index].position = Vector2(x, y)
		skill_buttons[index].size = Vector2(slot_w - 2, slot_h)
	var modal_width: float = minf(w - 30.0, maxf(530.0, w * (0.82 if touch_mode or w < 1060 else 0.65)))
	modal.position = Vector2((w - modal_width) * 0.5, maxf(12.0, h * 0.09))
	modal.size = Vector2(modal_width, maxf(280.0, h * 0.82))
	if modal_body != null:
		# Crucial: ScrollContainer children must have a real text width, otherwise
		# Vietnamese dialogue can wrap to a single character per line.
		modal_body.custom_minimum_size.x = modal_width - 92.0
	if dialog_text != null and is_instance_valid(dialog_text):
		dialog_text.custom_minimum_size.x = maxf(200.0, modal_width - 240.0)

func _process(delta: float) -> void:
	if game == null:
		return
	var cult: Cultivation021 = game.save_data.cultivation
	header_left.text = "PHƯƠNG NGUYÊN"
	realm_label.text = cult.label()
	hp_text.text = "Máu  %d / %d" % [game.save_data.hp, game.save_data.max_hp]
	essence_text.text = "Chân nguyên  %.0f / %.0f" % [cult.essence, cult.max_essence()]
	aptitude_label.text = "Tư chất Bính 44%%  ·  %d nguyên thạch" % game.save_data.inventory.count("nguyen_thach")
	header_right.text = ("QA | " if game.qa_mobility_session else "") + str(game.area.map_data.get("name", "Thanh Mao Sơn"))
	hp_bar.max_value = float(game.save_data.max_hp)
	hp_bar.value = float(game.save_data.hp)
	essence_bar.max_value = maxf(1.0, cult.max_essence())
	essence_bar.value = cult.essence
	shield_label.text = "NGỌC BÌ  %.0f/%.0f HP  ·  %.1fs" % [game.gu_system.shield_hp, game.gu_system.shield_max_hp, game.gu_system.shield_time] if game.gu_system.shield_active else ("NGỌC BÌ · HỒI %.1fs" % game.gu_system.shield_cooldown if game.gu_system.shield_cooldown > 0 else "")
	if game.mobility.active():
		shield_label.text += "   • %s · %.2f nguyên/giây · BẤM LẠI ĐỂ TẮT" % ["KIẾM ĐỘN" if game.mobility.mode == "sword" else "CỐT DỰC", game.mobility.flight_upkeep]
	if quest_label != null:
		var obj: Dictionary = StoryQuestsScript.current_objective(game.save_data)
		quest_label.text = "%s · %s" % [str(obj.get("chapter", "")), str(obj.get("goal", ""))]
	var boss: Enemy021 = game.get_active_boss()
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
	for i in range(9):
		var skill: Button = skill_buttons[i]
		var gu_id: String = game.save_data.inventory.loadout[i + 1]
		var entry: Dictionary = game.gu_system.database.get(gu_id, {})
		var remaining: float = maxf(0.0, float(game.save_data.inventory.cooldown_until.get(gu_id, 0)) - game.elapsed)
		skill.text = "%.0f" % ceilf(remaining) if remaining > 0.05 else ""
		if remaining > skill_cd_seen[i]:
			skill_cd_seen[i] = remaining
		elif remaining <= 0.0:
			skill_cd_seen[i] = 0.0
		var shade: Panel = skill_cd_shades[i]
		shade.visible = remaining > 0.0
		if shade.visible:
			var frac: float = clampf(remaining / maxf(skill_cd_seen[i], 0.01), 0.0, 1.0)
			shade.position = Vector2(3, 3)
			shade.size = Vector2(maxf(skill.size.x - 6.0, 1.0), maxf((skill.size.y - 6.0) * frac, 1.0))
		skill.tooltip_text = "%d · %s" % [i + 1, str(entry.get("name", "Chưa gán Cổ"))]
		skill.disabled = false
		var skill_tint: Color = Color(0.78, 0.89, 0.84) if remaining <= 0.0 else Color(0.51, 0.62, 0.60)
		skill.add_theme_color_override("font_color", skill_tint)
		skill.modulate = Color(1.0, 1.0, 1.0, 1.0) if remaining <= 0 else Color(0.68, 0.75, 0.79, 0.98)
		if entry.has("icon") and ResourceLoader.exists(str(entry["icon"])):
			skill.icon = load(str(entry["icon"]))
		else:
			skill.icon = null
	if toast_timer > 0:
		toast_timer -= delta
		if toast_timer <= 0:
			toast.text = ""
	if toast_panel != null:
		toast_panel.visible = toast.text != ""
		var toast_alpha: float = clampf(toast_timer / 0.45, 0.0, 1.0) if toast_timer > 0 else 0.0
		toast.modulate.a = toast_alpha
		toast_panel.modulate.a = toast_alpha
	if banner_timer > 0:
		banner_timer -= delta
		if banner_timer <= 0:
			banner.text = ""
	if banner_panel != null:
		banner_panel.visible = banner.text != ""
		var banner_alpha: float = clampf(banner_timer / 0.4, 0.0, 1.0) if banner_timer > 0 else 0.0
		banner.modulate.a = banner_alpha
		banner_panel.modulate.a = banner_alpha
	if modal.visible and aperture_display != null and aperture_text != null:
		aperture_text.text = "%s  ·  Tư chất Bính 44%%\nChân nguyên %.1f / %.0f\nÔn dưỡng %.1f%%\nNguyên thạch: %d" % [cult.label(), cult.essence, cult.max_essence(), cult.progress, game.save_data.inventory.count("nguyen_thach")]

func show_message(message: String) -> void:
	# Defensive guard: a notification during initialization may arrive
	# before _make_ui() has created its labels.
	if toast == null or not is_instance_valid(toast):
		return
	toast.text = message
	toast_timer = 3.0
	toast.modulate.a = 1.0

func show_area(name: String) -> void:
	if banner == null or not is_instance_valid(banner):
		return
	banner.text = name
	banner_timer = 2.0
	banner.modulate.a = 1.0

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

func close_modal() -> void:
	if modal_scroll != null:
		modal_scroll.scroll_vertical = 0
	modal.visible = false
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

func show_inventory() -> void:
	selected_gu = ""
	_clear_modal("TÚI CỔ  ·  Chạm Cổ rồi chọn phím 1–9")
	var counts: Label = _label("Đá %d   ·   Thảo %d   ·   Cổ liệu %d   ·   Nanh %d   ·   Da %d   ·   Thịt %d" % [game.save_data.inventory.count("nguyen_thach"), game.save_data.inventory.count("linh_thao"), game.save_data.inventory.count("co_lieu"), game.save_data.inventory.count("nanh_soi"), game.save_data.inventory.count("da_thu"), game.save_data.inventory.count("thit_rung")], 16)
	modal_body.add_child(counts)
	var boar_goods: Label = _label("Lợn rừng: Thịt %d  ·  Da %d  ·  Nanh %d" % [game.save_data.inventory.count("thit_lon_rung"), game.save_data.inventory.count("da_lon_rung"), game.save_data.inventory.count("nanh_lon_rung")], 15)
	modal_body.add_child(boar_goods)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_body.add_child(grid)
	# Cell width derives from the modal so the right column never spills
	# past the viewport; long Gu names clip instead of widening the grid.
	var cell_w: float = maxf(84.0, (modal_body.custom_minimum_size.x - 48.0) / 5.0)
	for gu_id in game.save_data.inventory.owned_gu:
		var data: Dictionary = game.gu_system.database.get(gu_id, {})
		if data.is_empty():
			continue
		var button: Button = _button("%s\n%s chuyển" % [str(data.get("name", gu_id)), str(data.get("rank", 1))], _select_gu.bind(gu_id))
		button.custom_minimum_size = Vector2(cell_w, 65)
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if ResourceLoader.exists(str(data.get("icon", ""))):
			button.icon = load(str(data["icon"]))
		grid.add_child(button)
	var note: Label = _label("Chỉ Cổ có công năng đã triển khai mới gán được. Cổ chưa hoàn thiện có nhãn riêng trong dữ liệu.", 15)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_body.add_child(note)

func _select_gu(gu_id: String) -> void:
	selected_gu = gu_id
	var data: Dictionary = game.gu_system.database.get(gu_id, {})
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
	var controls: HBoxContainer = HBoxContainer.new()
	modal_body.add_child(controls)
	controls.add_child(_button("Hấp thu 1 nguyên thạch", _on_action.bind("absorb")))
	controls.add_child(_button("Ôn dưỡng Bật/Tắt", game.toggle_nurturing))
	controls.add_child(_button("Đột phá", game.try_breakthrough))

func show_settings() -> void:
	_clear_modal("CÀI ĐẶT ĐIỀU KHIỂN")
	for choice in ["auto", "pc", "mobile"]:
		var desc: String = {"auto": "Tự động", "pc": "PC: bàn phím", "mobile": "Mobile: cảm ứng"}[choice]
		modal_body.add_child(_button(desc, set_mode.bind(choice)))
	modal_body.add_child(_button("Thư viện 11 model đã duyệt", show_model_gallery))
	modal_body.add_child(_button("F8 · QA thử Kiếm Độn / Cánh Dực / Hỏa Tiễn (không lưu)", game.start_mobility_qa))
	modal_body.add_child(_label("WASD: đi · Shift: chạy · J/L: quyền cước · E: tương tác\nK: Túi Cổ · C: Không Khiếu · R: hấp thu · T: ôn dưỡng\n1–9: kỹ năng · P: lưu · O: cài đặt", 15))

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
	# Gia lão has no approved concept portrait; the catalog mapped elder to
	# a young cultivator. Use the elder's own in-world idle frame instead.
	if str(npc_info.get("role", "")) == "elder" and ResourceLoader.exists("res://assets/v024/npc_elder_idle_8dir.png"):
		var elder_atlas := AtlasTexture.new()
		elder_atlas.atlas = load("res://assets/v024/npc_elder_idle_8dir.png")
		elder_atlas.region = Rect2(0, 0, 64, 96)
		portrait = elder_atlas
	if portrait != null:
		var portrait_frame: PanelContainer = PanelContainer.new()
		portrait_frame.add_theme_stylebox_override("panel", _tex_style("res://assets/ui/slot_frame.png", 16.0))
		portrait_frame.custom_minimum_size = Vector2(106, 120)
		portrait_column.add_child(portrait_frame)
		dialog_portrait = _portrait_widget(portrait)
		dialog_portrait.custom_minimum_size = Vector2(88, 102)
		portrait_frame.add_child(dialog_portrait)
	else:
		var insignia: Label = _label("◈", 35)
		portrait_column.add_child(insignia)
	var role_titles: Dictionary = {"elder": "Gia lão học đường", "waiter": "Tiểu nhị", "merchant": "Cổ thương", "herbalist": "Dược sư", "guard": "Hộ vệ", "hunter": "Thợ săn", "cultivator": "Cổ sư", "student": "Đệ tử", "villager": "Tộc nhân", "female": "Tộc nhân", "smith": "Thợ rèn"}
	var role_label: Label = _label(str(role_titles.get(str(npc_info.get("role", "")), "Tộc nhân")), 13)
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
	dialog_text.custom_minimum_size = Vector2(maxf(220.0, modal.size.x - 250.0), 118.0)
	dialog_text.add_theme_font_size_override("normal_font_size", 18)
	dialog_text.add_theme_color_override("default_color", Color(0.96, 0.93, 0.86))
	dialog_text.text = "\n\n".join(_dialog_lines(lines))
	content_row.add_child(dialog_text)
	var separator: HSeparator = HSeparator.new()
	var sep_style: StyleBoxLine = StyleBoxLine.new()
	sep_style.color = Color(0.79, 0.64, 0.36, 0.85)
	sep_style.thickness = 2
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
	gallery.columns = 3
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
		item.add_child(open_button)

func _show_model_sheet(model_id: String) -> void:
	var info: Dictionary = ModelPortraitCatalog0222.entry_for(model_id)
	_clear_modal(str(info.get("name", model_id)))
	var source: Texture2D = ModelPortraitCatalog0222.resource(model_id, true)
	if source != null:
		var preview: TextureRect = _portrait_widget(source)
		preview.custom_minimum_size = Vector2(540, 340)
		modal_body.add_child(preview)
	modal_body.add_child(_label("Ảnh concept tham chiếu, KHÔNG phải sprite animation Godot 8 hướng đã kiểm chứng.", 15))
	modal_body.add_child(_button("Trở lại 11 model", show_model_gallery))

func _dialog_action(action_id: String) -> void:
	close_modal()
	game.apply_dialog_choice(action_id)
