extends SceneTree

# Every reader and writer, including Main's automatic saves, uses a disposable path.
var path := "user://roundtrip-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _save() -> SaveData021:
	var save := SaveData021.new()
	save.save_path = path
	return save

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _check_corruption() -> void:
	var invalid := [
		'{"save_version":null}', '{"save_version":21.9}', '{"save_version":21,"hp":null}',
		'{"save_version":21,"control_mode":null}', '{"save_version":21,"hp":4.5}',
		'{"save_version":21,"area_positions":{"open_world_3d":{"x":1e99}}}',
		'{"save_version":21,"cooldowns_remaining":{"ngoc_bi":null}}',
		'{"save_version":21,"inventory":{"items":{"nguyen_thach":null}}}',
		'{"save_version":21,"pending_loot":{"loot":null}}',
		'{"save_version":21,"hp":5,"cultivation":{"rank":null}}',
		'{"save_version":21,'
	]
	var save := _save()
	for raw in invalid:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(raw)
		file.close()
		_check(not save.load_game() and save.hp == 100, "Accepted or partially applied " + raw)
	save.area_id = "bi_dong_hoa_tuu"
	_check(save.save_game(), "Failed to replace damaged save")
	_check(FileAccess.get_file_as_string(path + ".bak") == invalid.back(), "Original damaged save was lost")

func _open_game() -> Node:
	var game: Node = load("res://scenes/Main.tscn").instantiate()
	game.save_data = _save()
	root.add_child(game)
	return game

func _run() -> void:
	_check_corruption()
	var game := _open_game()
	var save: SaveData021 = game.save_data
	save.cultivation.awaken()
	save.cultivation.rank = 2
	save.cultivation.essence = save.cultivation.max_essence()
	save.inventory.obtain_gu("trinh_sat")
	save.inventory.equip("trinh_sat", 2, game.gu_system.database)
	save.inventory.obtain_gu("ngoc_bi")
	save.inventory.obtain_gu("cuong_luc")
	save.inventory.equip("ngoc_bi", 9, game.gu_system.database)
	save.inventory.equip("cuong_luc", 8, game.gu_system.database)
	game.use_gu(9)
	game.use_gu(9)
	game.use_gu(8)
	game.use_gu(2)
	game._process(1.5)
	for choice in ["mobile", "pc", "mobile"]:
		game.hud.set_mode(choice)
		var read := _save()
		_check(read.load_game() and read.control_mode == choice, "Did not persist " + choice)
		_check(game.hud.touch_mode == (choice == "mobile"), "Wrong HUD for " + choice)
	var before := FileAccess.get_file_as_string(path)
	game.start_mobility_qa()
	game.hud.set_mode("pc")
	game.hud.close_modal()
	game.use_gu(9)
	_check(game.gu_system.shield_active, "QA retained shield cooldown")
	game.save_now(false)
	_check(FileAccess.get_file_as_string(path) == before, "QA overwrote progress")
	game.queue_free()
	await process_frame
	game = _open_game()
	_check(game.hud.touch_mode and game.hud.mode == "mobile", "Lost mobile controls on reload")
	_check(is_equal_approx(game.scout_tracker.remaining, 10.5), "Lost active scouting")
	_check(is_equal_approx(game.gu_system.shield_cooldown, 10.5), "Lost shield cooldown")
	_check(is_equal_approx(game.gu_system.buffs.get("strength", 0.0), 14.5), "Lost active strength buff")
	_check(is_equal_approx(game.save_data.inventory.cooldown_until.get("cuong_luc", 0.0), 7.5), "Wrong remaining skill cooldown")
	# Flight is banned inside the cavern, so verify airborne reload outdoors.
	game._switch_world_3d("co_nguyet_trai")
	game.save_data.inventory.obtain_gu("canh_duc")
	game.save_data.inventory.equip("canh_duc", 5, game.gu_system.database)
	game.use_gu(5)
	game.player.global_position.y += 6.25
	game.save_now(false)
	game.queue_free()
	await process_frame
	game = _open_game()
	_check(game.mobility.is_airborne(), "Airborne targeting lost on reload")
	_check(absf(game.player.get_air_height() - 6.25) < 0.05, "Flight height lost on reload")
	for i in 20:
		await physics_frame
	_check(absf(game.player.get_air_height() - 6.25) < 0.05, "Flight height drifted after reload")
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(path + suffix)
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS save_roundtrip_runtime: corruption, controls, QA isolation and cooldowns")
	quit(0 if failures.is_empty() else 1)
