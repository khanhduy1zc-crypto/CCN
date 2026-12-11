extends Node2D
class_name Pickup021

# A world object, never the square icon used inside the inventory UI.
const WORLD_SPRITES: Dictionary = {
	"linh_thao": "herb",
	"nguyen_thach": "ore",
	"co_lieu": "material",
	"nanh_soi": "fang",
	"da_thu": "hide",
	"thit_rung": "meat",
	"go_rung": "wood",
	"thit_lon_rung": "boar_meat",
	"da_lon_rung": "boar_hide",
	"nanh_lon_rung": "boar_tusk"
}
var pickup_id: String = ""
var item_id: String = "linh_thao"
var amount: int = 1
var label_name: String = ""
var texture: Texture2D
var time: float = 0.0
var hint: Label

func configure(data: Dictionary, position_world: Vector2) -> void:
	pickup_id = str(data.get("id", ""))
	item_id = str(data.get("item_id", "linh_thao"))
	amount = int(data.get("amount", 1))
	label_name = str(data.get("label", item_id))
	position = position_world
	var style: String = str(WORLD_SPRITES.get(item_id, "material"))
	var asset_path: String = "res://assets/world_pickups/%s.png" % style
	if ResourceLoader.exists(asset_path):
		texture = load(asset_path)
	hint = Label.new()
	hint.text = label_name
	hint.position = Vector2(-65, -57)
	hint.size = Vector2(130, 25)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color("f3e6bf"))
	hint.add_theme_color_override("font_outline_color", Color("142b2a"))
	hint.add_theme_constant_override("outline_size", 3)
	hint.add_theme_font_size_override("font_size", 13)
	add_child(hint)
	hint.visible = false

func _process(delta: float) -> void:
	time += delta
	# Simple plant idle movement; no levitating inventory-icon cards.
	queue_redraw()

func show_near_player(near: bool) -> void:
	if hint != null:
		hint.visible = near

func _draw() -> void:
	draw_ellipse_shadow()
	if texture != null:
		var sway: float = sin(time * 2.1) * 0.7 if item_id == "linh_thao" else 0.0
		draw_texture_rect(texture, Rect2(-24 + sway, -47, 48, 48), false)

func draw_ellipse_shadow() -> void:
	draw_circle(Vector2(0, -2), 13, Color(0.02, 0.07, 0.05, 0.28))
