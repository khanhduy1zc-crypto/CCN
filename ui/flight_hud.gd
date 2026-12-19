extends Control

# Altitude is measured from the terrain, not the Gu's internal launch timer.
var game
var panel: Panel
var readout: Label
var instructions: Label
var gauge: ProgressBar
var warning: Label
var up: Button
var down: Button
var finger := -1
var blocked_time := 0.0

func setup(hud: Control) -> void:
	game = hud.game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel = Panel.new()
	panel.add_theme_stylebox_override("panel", hud._panel_style())
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.position = Vector2(14, 159)
	panel.size = Vector2(332, 81)
	readout = hud._label("", 15)
	readout.add_theme_color_override("font_color", Color("9ceae6"))
	panel.add_child(readout)
	readout.position = Vector2(12, 6)
	gauge = hud._meter(Color("71d0e7"))
	gauge.reparent(panel, false)
	gauge.position = Vector2(12, 32)
	gauge.size = Vector2(308, 6)
	instructions = hud._label("", 13)
	instructions.position = Vector2(12, 41)
	panel.add_child(instructions)
	warning = hud._label("", 15)
	warning.add_theme_color_override("font_color", Color("ffd88b"))
	warning.add_theme_constant_override("outline_size", 5)
	add_child(warning)
	up = hud._button("Nâng", _release)
	down = hud._button("Hạ", _release)
	for button in [up, down]:
		add_child(button)
		button.size = Vector2(95, 55)
		button.button_down.connect(_hold.bind(1.0 if button == up else -1.0))
		button.button_up.connect(_release)
		button.hide()
	panel.hide()

func _hold(axis: float) -> void:
	if panel.visible and not game.dialog_open:
		game.flight_touch_axis = axis

func _release() -> void:
	finger = -1
	game.flight_touch_axis = 0.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and game != null:
		_release()

func _input(event: InputEvent) -> void:
	# A second finger must work even while the first holds the joystick.
	if not up.visible or not event is InputEventScreenTouch:
		return
	if event.pressed and finger == -1:
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		for button in [up, down]:
			if button.get_rect().has_point(point):
				finger = event.index
				_hold(1.0 if button == up else -1.0)
				get_viewport().set_input_as_handled()
				return
	elif not event.pressed and event.index == finger:
		_release()
		get_viewport().set_input_as_handled()

func layout(viewport_size: Vector2) -> void:
	up.position = viewport_size - Vector2(205, 86)
	down.position = viewport_size - Vector2(106, 86)

func refresh(touch: bool, delta: float) -> void:
	var actor = game.player
	var flying: bool = game.mobility.active() and not game.dialog_open
	panel.visible = flying
	up.visible = flying and touch
	down.visible = up.visible
	if not up.visible and (finger >= 0 or game.flight_touch_axis != 0.0):
		_release()
	blocked_time = 0.32 if actor.obstacle_blocked else maxf(0.0, blocked_time - delta)
	warning.position = Vector2(22, 245 if flying else 159)
	warning.text = "Vướng vật cản" if blocked_time > 0.0 and not game.dialog_open else ""
	if not flying:
		return
	var height: float = actor.get_air_height()
	var state := "Giữ cao độ"
	if actor.flight_input > 0:
		state = "Đạt trần" if height >= actor.MAX_FLIGHT_HEIGHT - 0.05 else "Nâng cao"
	elif actor.flight_input < 0:
		state = "Đạt đáy" if height <= actor.MIN_FLIGHT_HEIGHT + 0.05 else "Hạ thấp"
	elif height < actor.MIN_FLIGHT_HEIGHT - 0.05:
		state = "Cất cánh"
	gauge.max_value = actor.MAX_FLIGHT_HEIGHT
	gauge.value = height
	var mode := "Kiếm Độn" if game.mobility.mode == "sword" else "Cốt Dực"
	readout.text = "%s   ·   %.1f / %.1f m   ·   %s" % [mode, height, gauge.max_value, state]
	var slot: int = game.save_data.inventory.loadout.find(game.mobility.gu_id())
	var landing := "Ô %d hạ cánh" % slot if slot >= 0 else "Gán Cổ để hạ cánh"
	var controls := "Giữ Nâng / Hạ" if touch else "Space nâng  ·  Ctrl hạ"
	var direction: Vector3 = actor.velocity if Vector2(actor.velocity.x, actor.velocity.z).length_squared() > 0.1 else actor.facing
	var bearing := posmod(roundi(atan2(direction.x, -direction.z) * 4.0 / PI), 8)
	var heading: String = ["Bắc", "Đông Bắc", "Đông", "Đông Nam", "Nam", "Tây Nam", "Tây", "Tây Bắc"][bearing]
	instructions.text = "%s   ·   %s\n%s   ·   Tiêu hao %.2f chân nguyên/s" % [controls, landing, heading, game.mobility.flight_upkeep]
	if game.save_data.cultivation.essence <= game.mobility.flight_upkeep * 4.0:
		warning.text = "Sắp cạn chân nguyên · Hạ cánh ngay"
