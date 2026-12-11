extends Node2D
# Open res://scenes/SpriteProductionReview.tscn and press F6 to inspect all
# 8 compass directions of the ACTUAL production frames on screen.
# Uses the exact DirectionSprite021 code path used by Player021.
const COMPASS: Array[String] = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
var models: Array[DirectionSprite021] = []
var mode: String = "walk"

func _ready() -> void:
	var title: Label = Label.new()
	title.text = "PHƯƠNG NGUYÊN  ·  WORLD SPRITE v0.22.4  ·  8 HƯỚNG THẬT"
	title.position = Vector2(60, 24)
	title.add_theme_font_size_override("font_size", 25)
	add_child(title)
	var info: Label = Label.new()
	info.text = "[1] ĐỨNG    [2] ĐI    [3] CHẠY    ·    F6: CHẠY RIÊNG CẢNH KIỂM TRA  ·    SPRITE GỐC 32×48, HIỂN THỊ ×2 NEAREST"
	info.position = Vector2(60, 67)
	info.add_theme_font_size_override("font_size", 15)
	add_child(info)
	for i in range(8):
		var direction: String = COMPASS[i]
		var label: Label = Label.new()
		label.position = Vector2(65 + i * 145, 166)
		label.text = direction
		label.add_theme_font_size_override("font_size", 24)
		add_child(label)
		var actor: DirectionSprite021 = DirectionSprite021.new()
		actor.position = Vector2(88 + i * 145, 337)
		actor.scale = Vector2(2, 2) # Integer presentation scale only, NEVER filter/squash textures.
		add_child(actor)
		actor.setup_character()
		actor.play_state(mode, direction)
		models.append(actor)

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("101a1e"))
	for i in range(8):
		var left: float = 49.0 + i * 145.0
		draw_rect(Rect2(left, 130, 115, 265), Color("1e3236"))
		draw_line(Vector2(left + 10, 353), Vector2(left + 105, 353), Color("6f7c70"), 2.0)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1: mode = "idle"
		KEY_2: mode = "walk"
		KEY_3: mode = "run"
		_: return
	for i in range(models.size()):
		models[i].play_state(mode, COMPASS[i])
