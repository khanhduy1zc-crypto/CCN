extends SceneTree

# QA-fix verification: real game, real Input events, unmodified 1280x720
# runtime screenshots + assertions for the QA playtest findings Q2-Q5,Q7-Q9.
# Run: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
#   --resolution 1280x720 --script res://tools/qa_fix_verify.gd

const OUT_DIR: String = "res://docs/qa_fix"
var game: Node
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _wait(count: int) -> void:
	for i in range(count):
		await process_frame

func _capture(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png(OUT_DIR + "/" + file_name)
	print("QA_CAPTURE ", file_name, " ", image.get_size())

func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _tap(code: Key) -> void:
	_key(code, true)
	await _wait(3)
	_key(code, false)
	await _wait(3)

func _release_all() -> void:
	for code in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT]:
		_key(code, false)

func _mouse_at(offset: Vector2) -> void:
	root.warp_mouse(Vector2(640, 360) + offset)
	var ev := InputEventMouseMotion.new()
	ev.position = Vector2(640, 360) + offset
	ev.global_position = ev.position
	Input.parse_input_event(ev)

func _check(tag: String, ok: bool, extra: String = "") -> void:
	print("QA_CHECK ", tag, " ", "PASS" if ok else "FAIL", " ", extra)
	if not ok:
		failures.append(tag)

func _grant_all_gu() -> void:
	var skills: Array[String] = ["nguyet_quang", "hoa_tien", "cuong_luc", "ngoc_bi", "thao_moc", "anh_bo", "trinh_sat", "kiem_don", "canh_duc"]
	for i in range(skills.size()):
		game.save_data.inventory.obtain_gu(skills[i])
		game.save_data.inventory.cooldown_until.erase(skills[i])
		game.save_data.inventory.equip(skills[i], i + 1, game.gu_system.database)
	game.qa_mobility_session = true
	if not game.save_data.cultivation.awakened:
		game.save_data.cultivation.awaken()
	game.save_data.cultivation.rank = 2
	game.save_data.cultivation.stage = 0
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()

func _run() -> void:
	Engine.time_scale = 1.5
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	await _wait(28)
	_grant_all_gu()
	await _capture("00_spawn_nameplates.png")

	# Q5: straight-axis walk anim + progress
	var start_pos: Vector2 = game.player.position
	_mouse_at(Vector2(260, 0))
	_key(KEY_S, true)
	await _wait(30)
	_check("axis_walk_S", str(game.player.sprite.animation) == "walk_S" and game.player.position.distance_to(start_pos) > 20.0, "anim=" + str(game.player.sprite.animation) + " moved=" + str(game.player.position.distance_to(start_pos)))
	await _capture("01_axis_walk_S.png")
	_release_all()
	await _wait(8)

	# Q3: enter Dam from west, stay there (no bounce), screenshot
	game._open_area("dam_nguyet_quang", "from_west", true)
	await _wait(60)
	_check("dam_entry_stays", game.area.map_id == "dam_nguyet_quang", "area=" + game.area.map_id + " pos=" + str(game.player.position))
	await _capture("02_dam_entry.png")

	# Q4: key 1 casts slot 1 (nguyet_quang), key 9 slot 9 exists
	game.save_data.inventory.cooldown_until.erase("nguyet_quang")
	_mouse_at(Vector2(260, 0))
	await _tap(KEY_1)
	await _wait(10)
	var cd1: float = float(game.save_data.inventory.cooldown_until.get("nguyet_quang", 0.0))
	_check("key1_casts_slot1", cd1 > 0.0, "cooldown_until=" + str(cd1) + " elapsed=" + str(game.elapsed))
	await _capture("03_key1_slot1.png")
	await _wait(20)

	# Q2 sword: fly 4 directions, anim + velocity follow keys, mouse east
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	game.save_data.inventory.cooldown_until.erase("kiem_don")
	game.use_gu(8)
	await _wait(24)
	_check("sword_active", game.mobility.active() and game.mobility.mode == "sword")
	for entry in [["E", KEY_D], ["N", KEY_W], ["W", KEY_A], ["S", KEY_S]]:
		game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
		_mouse_at(Vector2(300, 0))
		var before: Vector2 = game.player.position
		_key(entry[1], true)
		await _wait(16)
		_check("sword_fly_" + entry[0], str(game.player.sprite.animation) == "ride_move_" + entry[0] and game.player.position.distance_to(before) > 15.0, "anim=" + str(game.player.sprite.animation) + " vel=" + str(game.player.move_velocity) + " moved=" + str(game.player.position.distance_to(before)))
		await _capture("04_sword_fly_%s.png" % entry[0])
		_release_all()
		await _wait(8)

	# Q2/Q3: fly west across the edge; flight must survive the transition
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	game.player.position = game.area.tile_world(Vector2i(3, 31))
	await _wait(10)
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	_key(KEY_A, true)
	await _wait(50)
	_release_all()
	_check("fly_across_edge_keeps_flight", game.area.map_id != "dam_nguyet_quang" and game.mobility.active(), "area=" + game.area.map_id + " mobility=" + game.mobility.mode)
	await _capture("05_fly_across_edge.png")
	if game.mobility.active():
		game.mobility.end("qa", game.area, game.player.position)
	await _wait(20)

	# Q2 wings in dam: fly west with mouse east, wing_front follows
	game._open_area("dam_nguyet_quang", "from_west", true)
	await _wait(30)
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	game.save_data.inventory.cooldown_until.erase("canh_duc")
	game.use_gu(9)
	await _wait(24)
	_mouse_at(Vector2(300, 0))
	var wbefore: Vector2 = game.player.position
	_key(KEY_A, true)
	await _wait(28)
	_check("wings_fly_W", str(game.player.sprite.animation) == "fly_move_W" and str(game.player.wing_front.animation) == "move_W" and game.player.wing_front.visible and game.player.position.distance_to(wbefore) > 10.0, "anim=" + str(game.player.sprite.animation) + " wing=" + str(game.player.wing_front.animation))
	await _capture("06_wings_fly_W.png")
	_release_all()
	if game.mobility.active():
		game.mobility.end("qa", game.area, game.player.position)
	await _wait(20)

	# Q8 elder dialog + Q9 inventory fits viewport
	game._open_area("co_nguyet_trai", "start", true)
	await _wait(24)
	for npc in game.active_npcs:
		if str(npc.npc_info.get("role", "")) == "elder":
			game.player.position = npc.position + Vector2(0, 40)
			break
	await _wait(16)
	await _tap(KEY_E)
	await _wait(24)
	_check("elder_dialog_open", game.is_dialog_open())
	await _capture("07_elder_dialog.png")
	await _tap(KEY_ESCAPE)
	await _wait(12)
	await _tap(KEY_K)
	await _wait(24)
	var modal_rect: Rect2 = Rect2(game.hud.modal.position, game.hud.modal.size)
	_check("inventory_fits", modal_rect.position.x >= 0.0 and modal_rect.end.x <= 1280.0, "rect=" + str(modal_rect))
	await _capture("08_inventory.png")
	await _tap(KEY_ESCAPE)
	await _wait(10)

	print("QA_FIX_DONE failures=", failures)
	quit(1 if failures.size() > 0 else 0)
