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
	near_distance = 325.0 if is_landmark else (255.0 if important else 155.0)
	var display_name: String = str(data.get("name", data.get("label", "")))
	text = display_name
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 8
	add_theme_font_size_override("font_size", 15 if is_landmark else 14)
	add_theme_color_override("font_color", Color("eadcb8") if is_landmark else Color("e3f5e7"))
	add_theme_color_override("font_outline_color", Color(0.025, 0.075, 0.08, 0.95))
	add_theme_constant_override("outline_size", 4)
	custom_minimum_size = Vector2(180, 26)
	size = Vector2(180, 26)
	position = Vector2(-90, -96 if not is_landmark else -26)
	visible = false

func _process(_delta: float) -> void:
	if game == null or game.player == null:
		return
	var distance_to_player: float = global_position.distance_to(game.player.global_position)
	visible = distance_to_player < near_distance
