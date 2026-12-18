extends Node3D
class_name DamagePopup3D

const DURATION: float = 0.65

var _elapsed: float = 0.0
var _base_color: Color = Color(1.0, 0.9, 0.4)
var _label: Label3D = null
var _start_y: float

## Spawns a floating billboard 3D damage/feedback popup at `at` under `parent`.
static func spawn(parent: Node, at: Vector3, text_val: String, color: Color = Color(1.0, 0.9, 0.4)) -> void:
	if parent == null:
		return
	var popup: DamagePopup3D = new()
	parent.add_child(popup)
	popup.configure(at, text_val, color)

## Initializes the popup position, text, color, and billboard Label3D styling.
func configure(at: Vector3, text_val: String, color: Color = Color(1.0, 0.9, 0.4)) -> void:
	position = at + Vector3.UP * 0.15
	_elapsed = 0.0
	_base_color = color
	_start_y = position.y

	if _label != null and is_instance_valid(_label):
		_label.queue_free()
	_label = Label3D.new()
	_label.text = text_val
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.modulate = color
	_label.outline_modulate = Color(0.08, 0.13, 0.15, color.a)
	_label.outline_size = 9
	_label.font_size = 44 if text_val.length() <= 6 else 35
	_label.pixel_size = 0.01
	_label.scale = Vector3.ONE * 1.28
	add_child(_label)

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= DURATION:
		queue_free()
		return
	var t: float = clampf(_elapsed / DURATION, 0.0, 1.0)
	# Keep successive combo hits (0.24 s apart) separated through the fade.
	position.y = _start_y + 1.8 * t
	if _label != null:
		var pop_scale: float = lerpf(1.28, 1.0, minf(t * 3.5, 1.0))
		_label.scale = Vector3.ONE * pop_scale
		var alpha: float = clampf((DURATION - _elapsed) / (DURATION * 0.42), 0.0, 1.0)
		_label.modulate = Color(_base_color.r, _base_color.g, _base_color.b, _base_color.a * alpha)
		_label.outline_modulate = Color(0.08, 0.13, 0.15, _base_color.a * alpha)
