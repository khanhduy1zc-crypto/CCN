extends Control
class_name Joystick021

var vector: Vector2 = Vector2.ZERO
var active_finger: int = -1
var base_center: Vector2 = Vector2(75, 75)
var radius: float = 52.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(150, 150)
	visibility_changed.connect(_reset)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_reset()

func _reset() -> void:
	active_finger = -1
	vector = Vector2.ZERO
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and active_finger == -1:
			active_finger = event.index
			_update_vector(event.position)
			accept_event()
		elif not event.pressed and event.index == active_finger:
			_reset()
			accept_event()
	elif event is InputEventScreenDrag and event.index == active_finger:
		_update_vector(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and active_finger < 0:
		if event.pressed:
			active_finger = -2
			_update_vector(event.position)
		else:
			_reset()
		accept_event()
	elif event is InputEventMouseMotion and active_finger == -2:
		_update_vector(event.position)
		accept_event()

func _update_vector(location: Vector2) -> void:
	var distance: Vector2 = location - base_center
	vector = distance.limit_length(radius) / radius
	queue_redraw()

func _draw() -> void:
	draw_circle(base_center, radius + 15.0, Color(0.03, 0.13, 0.12, 0.38))
	draw_arc(base_center, radius, 0.0, TAU, 48, Color(0.68, 0.84, 0.74, 0.6), 2.0, true)
	draw_circle(base_center + vector * radius, 26.0, Color(0.09, 0.26, 0.23, 0.89))
	draw_arc(base_center + vector * radius, 25.0, 0.0, TAU, 28, Color(0.91, 0.78, 0.49, 0.88), 2.0, true)
