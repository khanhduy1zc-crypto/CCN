extends SceneTree

# Drive the same input path as the running game. QA mode keeps disk saves untouched.
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)

func _touch(control: Control, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 3
	event.position = control.get_global_rect().get_center()
	event.pressed = pressed
	root.push_input(event, true)

func _run() -> void:
	var game: Node = load("res://scenes/Main.tscn").instantiate()
	game.qa_mobility_session = true
	root.add_child(game)
	game.start_mobility_qa()
	var hud: TouchHud021 = game.hud
	var inventory: GuInventory021 = game.save_data.inventory
	await process_frame
	await process_frame
	for label in [hud.player_name, hud.header_left, hud.player_stats, hud.essence_stats, hud.shield_label]:
		_check(hud.header_panel.get_rect().encloses(label.get_rect()), "Player text exceeds header")
	_check(not hud.flight.panel.visible and not hud.flight.up.visible, "Flight controls visible on ground")
	for button in hud.skill_buttons:
		_check(button.icon != null, "Missing icon on a populated hotbar")
	game.use_gu(7)
	game.use_gu(0)
	_check(not inventory.cooldown_until.has("thao_moc") and not inventory.cooldown_until.has("hoi_nguyen"), "Full resources wasted recovery skills")
	game.save_data.hp -= 3
	game.use_gu(7)
	_check(game.save_data.hp == game.save_data.max_hp, "Health cap was not respected")
	game.use_gu(0)
	_check(game.save_data.cultivation.essence == game.save_data.cultivation.max_essence(), "Essence cap was not respected")
	hud.mode = "mobile"
	hud._layout_all()
	hud.joystick.active_finger = 2
	hud.joystick.vector = Vector2.RIGHT
	_key(KEY_K)
	_check(hud.inventory_open and hud.modal_backdrop.visible and game.dialog_open, "Inventory did not block the game")
	_check(hud.modal_backdrop.get_rect().size == hud.get_viewport_rect().size, "Backdrop does not cover viewport")
	_check(hud.joystick.vector == Vector2.ZERO and hud.joystick.active_finger == -1, "Movement stuck after opening bag")
	hud._select_gu("nguyet_quang")
	var energy: float = game.save_data.cultivation.essence
	_key(KEY_2)
	await process_frame
	await process_frame
	_check(inventory.loadout[2] == "nguyet_quang" and inventory.loadout[1] == "", "Number key failed to move skill in inventory")
	_check(game.save_data.cultivation.essence == energy, "Inventory input cast a skill")
	_check(hud.skill_buttons[1].icon == null and hud.skill_buttons[2].icon != null, "Hotbar retained stale icon")
	_check(hud.modal_body.size.x <= hud.modal_scroll.size.x, "Inventory clips horizontally")
	hud._select_gu("tuu_trung")
	_key(KEY_2)
	_check(inventory.loadout[2] == "nguyet_quang", "Passive Gu replaced active slot")
	hud._select_gu("nguyet_quang")
	_key(KEY_ESCAPE)
	_check(not game.dialog_open and not hud.modal_backdrop.visible and hud.selected_gu == "", "Esc did not clear selection")
	hud.show_settings()
	_key(KEY_3)
	_check(inventory.loadout[2] == "nguyet_quang", "Stale selection changed a slot in settings")
	hud.close_modal()
	hud.joystick.vector = Vector2.LEFT
	_key(KEY_M)
	_check(hud.is_world_map_open() and hud.world_map.map_texture != null, "Map failed to open and bake")
	_check(hud.joystick.vector.is_zero_approx(), "Map retained joystick input")
	_key(KEY_M)
	_check(not hud.is_world_map_open() and not game.dialog_open, "Map failed to release player")
	hud.show_dialog("Học đường", ["Hãy đến gặp Gia lão để dự lễ Khai Khiếu."], [])
	await process_frame
	await process_frame
	_check(hud.dialog_text.size.x > 350.0, "Dialogue collapsed into a narrow column")
	_check(hud.dialog_text.get_global_rect().end.x <= hud.modal.get_global_rect().end.x, "Dialogue text exceeded panel")
	hud.close_modal()
	game.use_gu(5)
	_check(game.mobility.active(), "Expected active wing flight")
	await process_frame
	await process_frame
	_check(not hud.skill_cd_labels[5].visible, "Cooldown obscured the active landing button")
	_check(hud.flight.panel.visible and hud.flight.readout.text.contains("m") and hud.flight.instructions.text.contains("Ô 5"), "Altitude or manual landing hint missing")
	_check(hud.flight.up.visible and not hud.flight.up.get_rect().intersects(hud.buttons["Hút"].get_rect()), "Flight button overlaps action")
	_check(hud.get_viewport_rect().encloses(hud.flight.down.get_rect()), "Flight controls exceed viewport")
	hud.joystick.active_finger = 2
	_touch(hud.flight.up, true)
	_check(game.flight_touch_axis == 1.0 and hud.joystick.active_finger == 2, "Second finger could not ascend while moving")
	_touch(hud.flight.up, false)
	_check(game.flight_touch_axis == 0.0, "Altitude input remained after release")
	_touch(hud.flight.down, true)
	_check(game.flight_touch_axis == -1.0, "Failed to descend via touch")
	hud.show_aperture()
	_check(game.flight_touch_axis == 0.0, "Opening a modal retained altitude input")
	_touch(hud.flight.down, false)
	_check(hud.nurture_button.disabled, "Cultivation still enabled while flying")
	hud.close_modal()
	hud.show_inventory()
	hud._select_gu("nguyet_quang")
	_key(KEY_5)
	_check(inventory.loadout[5] == "canh_duc", "Removed only manual landing control")
	hud.close_modal()
	game.use_gu(5)
	_check(not game.mobility.active(), "Unable to land after editing loadout")
	await process_frame
	await process_frame
	_check(not hud.flight.panel.visible and not hud.flight.up.visible, "Flight controls visible after landing")
	game.queue_free()
	await process_frame
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS hud_interaction_runtime: inventory, input isolation, skill icons, joystick, map and layout")
	quit(0 if failures.is_empty() else 1)
