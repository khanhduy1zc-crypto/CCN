extends SceneTree

# Loop-2 independent QA regressions: flight must not trigger ground
# interactions, portal prompt is edge-triggered, shop/rest/rumor dialogs
# stay open with context-specific text, full-resource services do not
# charge, combo state does not leak across worlds, and a new toast is
# never swallowed by an earlier one.
var _errors: Array[String] = []
var game: Node

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	print("LOOP2 %s: %s" % ["OK" if ok else "FAIL", message])
	if not ok:
		_errors.append(message)

func _frames(count: int) -> void:
	for _i in range(count):
		await physics_frame
		await process_frame

func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func _hold(codes: Array, frames: int) -> void:
	for code in codes:
		_key(code, true)
	for _i in range(frames):
		await physics_frame
	for code in codes:
		_key(code, false)
	await physics_frame

func _teleport(x: float, z: float) -> void:
	game.player.reset_motion()
	game.player.global_position = Vector3(x, game.world.get_walkable_height(x, z), z)
	game._snap_camera_to_player()

func _refill() -> void:
	game.save_data.hp = game.save_data.max_hp
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	game.save_data.inventory.cooldown_until.clear()
	game.toast_throttle = 0.0
	game.stun_timer = 0.0

func _land() -> void:
	game.hud.close_modal()
	await _frames(2)
	if game.mobility.active():
		game.use_gu(4 if game.mobility.mode == "sword" else 5)
		await _frames(80)
	game.hud.close_modal()
	await _frames(2)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	game = load("res://scenes/Main.tscn").instantiate()
	game.save_data.save_path = "user://loop2-qa-%d.json" % OS.get_process_id()
	root.add_child(game)
	await _frames(6)
	game.hud.close_modal()
	game.start_mobility_qa()
	game.hud.close_modal()
	await _frames(4)

	# 1. Flying over the cave mouth must not pop the portal dialog.
	_teleport(0.0, -80.0)
	_refill()
	game.use_gu(5)
	await _frames(70)
	_check(game.mobility.active() and game.player.get_air_height() > 2.0, "Wing flight airborne before portal")
	await _hold([KEY_W], 150)
	_check(not game.dialog_open, "No portal dialog while flying over cave mouth")
	_check(game.mobility.active(), "Flight not frozen by portal prompt")
	await _land()

	# 2. Interact (building/NPC/pickup) is blocked while flying.
	_teleport(36.0, 22.0)
	_refill()
	game.use_gu(5)
	await _frames(70)
	var npc = game.active_npcs[0]
	game.player.global_position = npc.global_position + Vector3(0.0, game.player.get_air_height(), 1.0)
	await _frames(5)
	game.perform_action("interact")
	await _frames(3)
	_check(not game.dialog_open, "No NPC/building dialog while flying")
	_check(game._nearest_pickup() == null, "No pickup prompt while flying")
	await _land()

	# 3. Portal prompt: opens on approach, does not re-pop while standing.
	_teleport(0.0, -88.0)
	await _frames(3)
	await _hold([KEY_W], 120)
	_check(game.dialog_open, "Portal dialog opens on ground approach")
	game.hud.close_modal()
	await _frames(200)
	_check(not game.dialog_open, "Portal dialog does not re-pop while standing at mouth")
	_teleport(0.0, -86.0)
	await _frames(5)
	await _hold([KEY_W], 120)
	_check(game.dialog_open, "Portal dialog re-arms after leaving and returning")
	game.hud.close_modal()
	await _frames(3)

	# 4. Shop stays open across purchases and refreshes.
	_teleport(36.0, 22.0)
	game.save_data.inventory.add("nguyen_thach", 30)
	var stones: int = game.save_data.inventory.count("nguyen_thach")
	var herbs: int = game.save_data.inventory.count("linh_thao")
	game.hud.show_dialog("Tiệm Cổ Trùng", ["Quầy"], game._shop_dialog_options())
	await _frames(2)
	game.hud._dialog_action("buy_herb")
	await _frames(2)
	_check(game.dialog_open and game.hud.modal.visible, "Shop dialog stays open after buying")
	_check(game.save_data.inventory.count("nguyen_thach") == stones - 2, "First herb charged 2 stones")
	game.hud._dialog_action("buy_herb")
	await _frames(2)
	_check(game.dialog_open, "Shop dialog stays open after second purchase")
	_check(game.save_data.inventory.count("linh_thao") == herbs + 2, "Two herbs bought in one visit")
	game.hud.close_modal()
	await _frames(2)

	# 5. Rumor text matches its context (shrine gia huan, not boar tip).
	var shrine_dlg: Dictionary = load("res://modules/story_quests.gd").building_dialog("shrine", {"label": "Từ đường", "interact": "shrine"}, game.save_data)
	game._dialog_rumor = str(shrine_dlg.get("rumor", ""))
	game.hud.show_dialog("Từ đường", shrine_dlg.get("lines", []), shrine_dlg.get("options", []))
	await _frames(2)
	game.hud._dialog_action("rumor")
	await _frames(2)
	_check(game.dialog_open, "Rumor keeps dialog open")
	_check(not game.hud.toast.text.contains("Gia huấn"), "Rumor text is in dialog, not a duplicate toast")
	_check(game.hud.dialog_text.text.contains("Gia huấn"), "Rumor replaces dialog lines")
	_check(game.hud.dialog_choices.get_child_count() == 3, "No duplicate close button in story dialog")
	game.hud.close_modal()
	await _frames(2)

	# 6. Full-resource services do not charge stones.
	_refill()
	stones = game.save_data.inventory.count("nguyen_thach")
	game.apply_dialog_choice("rest")
	_check(game.save_data.inventory.count("nguyen_thach") == stones, "Rest at full HP/essence is free")
	game.apply_dialog_choice("shrine_meditate")
	_check(game.save_data.inventory.count("nguyen_thach") == stones, "Shrine at full essence is free")
	game.save_data.hp = 40
	game.apply_dialog_choice("rest")
	_check(game.save_data.inventory.count("nguyen_thach") == stones - 2 and game.save_data.hp == game.save_data.max_hp, "Rest still heals and charges when hurt")

	# 7. Melee combo does not leak across world switch or death.
	_teleport(36.0, 22.0)
	game.melee_cooldown = 0.0
	game.melee_combo_step = 0
	game.perform_melee_combo()
	_check(game.melee_combo_step == 1 and game.melee_combo_timer > 0.0, "Combo started")
	game.apply_dialog_choice("enter_hoa_tuu")
	await _frames(4)
	_check(game.melee_combo_step == 0 and game.melee_combo_timer == 0.0, "Combo reset on cavern entry")
	game.hud.close_modal()
	game.melee_combo_step = 2
	game.melee_combo_timer = 0.8
	game.save_data.hp = 5
	game.damage_player(999)
	await _frames(3)
	_check(game.melee_combo_step == 0 and game.melee_combo_timer == 0.0, "Combo reset on death respawn")
	game.apply_dialog_choice("exit_hoa_tuu")
	await _frames(4)
	game.hud.close_modal()

	# 8. A new notice is not swallowed by an earlier toast.
	game.toast_throttle = 0.0
	game._notice("Thông báo thứ nhất")
	game._notice("Thông báo thứ hai khác hẳn")
	_check(game.hud.toast.text == "Thông báo thứ hai khác hẳn", "New toast replaces earlier toast immediately")

	# 9. Modal panel fits content instead of covering most of the screen.
	game.hud.show_inventory()
	await _frames(6)
	_check(game.hud.modal.size.y < 720.0 * 0.82, "Bag modal height fits content (%.0f)" % game.hud.modal.size.y)
	game.hud.close_modal()
	await _frames(2)

	if _errors.is_empty():
		print("PASS loop2_qa_regressions_runtime")
	else:
		for msg in _errors:
			push_error(msg)
	quit(0 if _errors.is_empty() else 1)
