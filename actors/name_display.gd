extends Label
class_name NameDisplay0212

# The name and future title/faction/status are kept in NPC/building JSON, not UI code.
var actor_data: Dictionary = {}
var game: Node
var near_distance: float = 240.0
var important: bool = false
var floating_position: Vector2 = Vector2.ZERO

func configure(data: Dictionary, main: Node, is_landmark: bool = false) -> void:
	actor_data = data.duplicate(true)
	game = main
	important = is_landmark or str(data.get("special", "")) != ""
	near_distance = 325.0 if is_landmark else (220.0 if important else 120.0)
	add_to_group("nameplates")
	var display_name: String = str(data.get("name", data.get("label", "")))
	text = display_name
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 8
	var font_size: int = 15 if is_landmark else 14
	add_theme_font_size_override("font_size", font_size)
	add_theme_color_override("font_color", Color("eadcb8") if is_landmark else Color("e3f5e7"))
	add_theme_color_override("font_outline_color", Color(0.025, 0.075, 0.08, 0.95))
	add_theme_constant_override("outline_size", 4)
	# Stage 4: soft dark pill behind the name so it stays readable over bright
	# roofs, water and pale stone; gold rim for landmarks/important NPCs,
	# muted teal for ordinary villagers. Width hugs the actual text.
	# Jade/gold nameplate matching the HUD frame system; flat fallback keeps
	# text-only checkouts (missing UI PNGs) readable.
	if ResourceLoader.exists("res://assets/ui/button_normal.png"):
		var plate := StyleBoxTexture.new()
		plate.texture = load("res://assets/ui/button_normal.png")
		plate.set_texture_margin_all(22.0)
		plate.content_margin_left = 10.0
		plate.content_margin_right = 10.0
		plate.content_margin_top = 2.0
		plate.content_margin_bottom = 2.0
		plate.modulate_color = Color(1, 1, 1, 0.92) if important else Color(0.82, 0.95, 0.90, 0.85)
		add_theme_stylebox_override("normal", plate)
	else:
		var pill := StyleBoxFlat.new()
		pill.bg_color = Color(0.03, 0.09, 0.085, 0.62) if not is_landmark else Color(0.10, 0.075, 0.03, 0.66)
		pill.border_color = Color(0.85, 0.70, 0.38, 0.55) if important else Color(0.45, 0.75, 0.68, 0.40)
		pill.set_border_width_all(1)
		pill.set_corner_radius_all(12)
		pill.content_margin_left = 10.0
		pill.content_margin_right = 10.0
		pill.content_margin_top = 2.0
		pill.content_margin_bottom = 2.0
		add_theme_stylebox_override("normal", pill)
	var text_width: float = get_theme_default_font().get_string_size(display_name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var pill_width: float = clampf(text_width + 24.0, 56.0, 230.0)
	custom_minimum_size = Vector2(pill_width, 25)
	size = Vector2(pill_width, 25)
	var stagger: float = float(absi(display_name.hash()) % 3) * 14.0 if not is_landmark else 0.0
	position = Vector2(-pill_width * 0.5, (-96.0 - stagger) if not is_landmark else -26.0)
	modulate.a = 0.0
	visible = false

func _process(_delta: float) -> void:
	if game == null or game.player == null:
		return
	var distance_to_player: float = global_position.distance_to(game.player.global_position)
	# Fade in over the outer third of the reveal radius instead of popping.
	var fade_span: float = maxf(near_distance * 0.35, 1.0)
	var alpha: float = clampf((near_distance - distance_to_player) / fade_span, 0.0, 1.0)
	# De-overlap crowded spawns: ordinary NPCs only show the 3 nearest
	# nameplates; important NPCs/landmarks always show.
	if not important and alpha > 0.02:
		var closer: int = 0
		for other in get_tree().get_nodes_in_group("nameplates"):
			if other == self or not is_instance_valid(other) or bool(other.get("important")):
				continue
			if other.global_position.distance_to(game.player.global_position) < distance_to_player:
				closer += 1
		if closer >= 3:
			alpha = 0.0
	modulate.a = alpha
	visible = alpha > 0.02
