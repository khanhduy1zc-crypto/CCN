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
var rare: bool = false
var label_name: String = ""
var texture: Texture2D
var time: float = 0.0
var hint: Label

func configure(data: Dictionary, position_world: Vector2) -> void:
	pickup_id = str(data.get("id", ""))
	item_id = str(data.get("item_id", "linh_thao"))
	amount = int(data.get("amount", 1))
	rare = bool(data.get("rare", false))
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
	_draw_halo()
	if texture != null:
		var sway: float = sin(time * 2.1) * 0.7 if item_id == "linh_thao" else 0.0
		draw_texture_rect(texture, Rect2(-24 + sway, -47, 48, 48), false)
	if rare:
		_draw_rare_sparkles()

func draw_ellipse_shadow() -> void:
	draw_circle(Vector2(0, -2), 13, Color(0.02, 0.07, 0.05, 0.28))

# Ground halo so pickups read at gameplay camera scale: a soft jade ring
# for ordinary finds, a pulsing double gold ring for rare ones.
func _draw_halo() -> void:
	var pulse: float = 0.5 + 0.5 * sin(time * 2.6)
	if rare:
		var radius: float = 27.0 + pulse * 3.0
		_draw_ellipse_ring(radius, Color(1.0, 0.78, 0.28, 0.55 + pulse * 0.35), 3.0)
		_draw_ellipse_ring(radius - 6.0, Color(1.0, 0.90, 0.52, 0.40 + pulse * 0.30), 2.0)
		draw_circle(Vector2(0, -3), 17.0, Color(1.0, 0.80, 0.32, 0.10 + pulse * 0.07))
	else:
		var radius: float = 23.0 + pulse * 2.0
		_draw_ellipse_ring(radius, Color(0.62, 0.95, 0.74, 0.34 + pulse * 0.24), 2.5)
		draw_circle(Vector2(0, -3), 14.0, Color(0.62, 0.95, 0.74, 0.07 + pulse * 0.05))

func _draw_ellipse_ring(radius: float, color: Color, width: float) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for i in range(33):
		var angle: float = float(i) * TAU / 32.0
		points.append(Vector2(cos(angle) * radius, -3.0 + sin(angle) * radius * 0.42))
	draw_polyline(points, color, width, true)

func _draw_rare_sparkles() -> void:
	for i in range(4):
		var angle: float = time * 1.7 + float(i) * TAU / 4.0
		var center: Vector2 = Vector2(cos(angle) * 24.0, -22.0 + sin(angle) * 9.0)
		var size: float = 3.2 + 1.2 * sin(time * 4.0 + float(i) * 1.7)
		var diamond: PackedVector2Array = PackedVector2Array([
			center + Vector2(0, -size), center + Vector2(size * 0.55, 0),
			center + Vector2(0, size), center + Vector2(-size * 0.55, 0)
		])
		draw_colored_polygon(diamond, Color(1.0, 0.86, 0.42, 0.85))
