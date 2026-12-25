extends Control
class_name Joystick021

var vector: Vector2 = Vector2.ZERO
var active_finger: int = -1
var base_center: Vector2 = Vector2(75, 75)
var radius: float = 52.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(150, 150)
	set_process_input(true)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and active_finger == -1:
			active_finger = event.index
			_update_vector(event.position)
			accept_event()
		elif not event.pressed and event.index == active_finger:
			active_finger = -1
			vector = Vector2.ZERO
			queue_redraw()
			accept_event()
	elif event is InputEventScreenDrag and event.index == active_finger:
		_update_vector(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			active_finger = -2
			_update_vector(event.position)
		else:
			active_finger = -1
			vector = Vector2.ZERO
			queue_redraw()
		accept_event()
	elif event is InputEventMouseMotion and active_finger == -2:
		_update_vector(event.position)
		accept_event()

func _update_vector(location: Vector2) -> void:
	var distance: Vector2 = location - base_center
	vector = distance.limit_length(radius) / radius
	queue_redraw()

func _draw() -> void:
	draw_circle(base_center + Vector2(0, 4), radius + 16.0, Color(0, 0, 0, 0.28))
	for ring in range(5):
		draw_circle(base_center, radius + 15.0 - float(ring) * 4.0, Color(0.03 + 0.014 * ring, 0.12 + 0.02 * ring, 0.11 + 0.016 * ring, 0.55))
	draw_arc(base_center, radius + 8.0, 0.0, TAU, 64, Color(0.85, 0.70, 0.42, 0.85), 2.0, true)
	draw_arc(base_center, radius, 0.0, TAU, 64, Color(0.55, 0.88, 0.74, 0.65), 1.5, true)
	for tick in range(8):
		var ta: float = float(tick) / 8.0 * TAU
		draw_circle(base_center + Vector2.from_angle(ta) * (radius + 8.0), 2.0, Color("f0d696"))
	var knob: Vector2 = base_center + vector * radius
	draw_circle(knob + Vector2(0, 3), 26.0, Color(0, 0, 0, 0.35))
	for ring in range(4):
		draw_circle(knob, 26.0 - float(ring) * 5.0, Color(0.07 + 0.03 * ring, 0.24 + 0.05 * ring, 0.21 + 0.04 * ring, 0.95))
	draw_arc(knob, 25.0, 0.0, TAU, 40, Color(0.92, 0.78, 0.49, 0.95), 2.2, true)
	draw_circle(knob + Vector2(-7, -8), 6.0, Color(1, 1, 1, 0.20))
	draw_circle(knob, 4.0, Color("60e0be"))
