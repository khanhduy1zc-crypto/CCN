extends SceneTree

const SAVE_PATH: String = "user://co_trung_v021.json"

var _original_save_existed: bool = false
var _original_save_contents: String = ""

func _initialize() -> void:
	call_deferred("_run_capture")

func _backup_save() -> void:
	_original_save_existed = FileAccess.file_exists(SAVE_PATH)
	if _original_save_existed:
		var old: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
		if old != null:
			_original_save_contents = old.get_as_text()
			old.close()

func _restore_save() -> void:
	if _original_save_existed:
		var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if file != null:
			file.store_string(_original_save_contents)
			file.close()
	elif FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

func _resolve_out_dir() -> String:
	var env_dir: String = OS.get_environment("CCN_QA_OUT_DIR").strip_edges()
	if env_dir != "":
		return env_dir
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	for idx in range(user_args.size()):
		var arg: String = user_args[idx]
		if arg.begins_with("--out-dir="):
			var val: String = arg.substr("--out-dir=".length()).strip_edges()
			if val != "":
				return val
		elif arg == "--out-dir" and idx + 1 < user_args.size():
			var next_val: String = user_args[idx + 1].strip_edges()
			if next_val != "":
				return next_val
	return OS.get_user_data_dir().path_join("qa_captures")

func _step_frames(count: int) -> void:
	for _i in range(count):
		await physics_frame
		await process_frame

func _refill_and_clear_cd(game: Node) -> void:
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	game.save_data.inventory.cooldown_until.clear()
	game.melee_cooldown = 0.0

func _find_enemy(game: Node, preferred_id: String = "") -> Node3D:
	for enemy in game.active_enemies:
		if not (enemy is Node3D) or not is_instance_valid(enemy) or str(enemy.get("state")) == "dead":
			continue
		if preferred_id != "" and str(enemy.spec.get("id", "")) == preferred_id:
			return enemy as Node3D
	for enemy in game.active_enemies:
		if enemy is Node3D and is_instance_valid(enemy) and str(enemy.get("state")) != "dead":
			return enemy as Node3D
	return null

func _capture_png(out_dir: String, filename: String) -> bool:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null or img.is_empty():
		push_error("capture_wuxia_qa: empty viewport image for " + filename)
		return false
	var target_path: String = out_dir.path_join(filename)
	var err: Error = img.save_png(target_path)
	if err != OK:
		push_error("capture_wuxia_qa: failed to save %s (err=%d)" % [target_path, err])
		return false
	print("CAPTURED ", target_path, " (", img.get_width(), "x", img.get_height(), ")")
	return true

func _run_capture() -> void:
	var out_dir: String = _resolve_out_dir()
	var mk_err: Error = DirAccess.make_dir_recursive_absolute(out_dir)
	if mk_err != OK and not DirAccess.dir_exists_absolute(out_dir):
		push_error("capture_wuxia_qa: could not create out_dir: " + out_dir)
		quit(1)
		return

	_backup_save()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	root.size = Vector2i(1280, 720)
	var main_scene: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	if main_scene == null:
		push_error("capture_wuxia_qa: Main.tscn missing")
		_restore_save()
		quit(1)
		return

	var game: Node = main_scene.instantiate()
	root.add_child(game)
	await _step_frames(4)

	game.qa_mobility_session = true
	game.start_mobility_qa()
	game.hud.close_modal()
	await _step_frames(4)

	var ok: bool = true

	# Shot 1: Open World — Co Nguyet Son Trai village plaza & traditional buildings
	game._camera_zoom = 1.24
	game.player.global_position = Vector3(0.0, game.world.get_walkable_height(0.0, 33.5), 33.5)
	game.player.face_aim(Vector3(0.0, 0.0, -1.0))
	game._snap_camera_to_player()
	for _s1 in range(8):
		game.player.face_aim(Vector3(0.0, 0.0, -1.0))
		await _step_frames(1)
	ok = ok and await _capture_png(out_dir, "shot_1_open_world_plaza.png")

	# Shot 2: Open World — Ngoai Trai river, arched bridge & bamboo grove
	game._camera_zoom = 1.28
	var bridge_x: float = game.world.get_river_center_x(22.0) - 10.5
	game.player.global_position = Vector3(bridge_x, game.world.get_walkable_height(bridge_x, 26.5), 26.5)
	game.player.face_aim(Vector3(1.0, 0.0, -0.35).normalized())
	game._snap_camera_to_player()
	for _s2 in range(8):
		game.player.face_aim(Vector3(1.0, 0.0, -0.35).normalized())
		await _step_frames(1)
	ok = ok and await _capture_png(out_dir, "shot_2_river_bridge_bamboo.png")

	# Shot 3: Hoa Tuu Cavern — main chamber, wine-spirit channels & inheritance sanctum
	game.apply_dialog_choice("enter_hoa_tuu")
	await _step_frames(4)
	game.hud.close_modal()
	game._camera_zoom = 1.28
	game.player.global_position = Vector3(0.0, game.world.get_walkable_height(0.0, -8.5), -8.5)
	game.player.face_aim(Vector3(0.0, 0.0, -1.0))
	game._snap_camera_to_player()
	for _s3 in range(8):
		game.player.face_aim(Vector3(0.0, 0.0, -1.0))
		await _step_frames(1)
	ok = ok and await _capture_png(out_dir, "shot_3_hoa_tuu_cavern.png")
	game._camera_zoom = 1.0

	# Return to Open World for elevated aerial combat & cast shots
	game.apply_dialog_choice("exit_hoa_tuu")
	await _step_frames(4)
	game.hud.close_modal()
	game.start_mobility_qa()
	await _step_frames(3)

	var boar_boss: Node3D = _find_enemy(game, "boss_thiet_bi_tru_vuong")
	var combat_center: Vector3 = boar_boss.global_position if boar_boss != null else Vector3(76.0, game.world.get_walkable_height(76.0, 10.0), 10.0)

	# Shot 4: Sword-flight elevated view performing downward attack & skill cast
	_refill_and_clear_cd(game)
	game.player.global_position = Vector3(combat_center.x - 2.2, combat_center.y, combat_center.z + 2.8)
	game.use_gu(4) # kiem_don sword flight
	await _step_frames(60)
	if boar_boss != null:
		boar_boss.global_position = combat_center
		boar_boss.velocity = Vector3.ZERO
		boar_boss.hp = boar_boss.max_hp
		boar_boss.state = "patrol"
	game.player.global_position = Vector3(combat_center.x - 1.6, combat_center.y + 4.25, combat_center.z + 2.6)
	game._snap_camera_to_player()
	await _step_frames(6)
	var aim_pt4: Vector3 = combat_center + Vector3(0.0, 0.75, 0.0)
	var aim_dir4: Vector3 = (aim_pt4 - (game.player.global_position + Vector3(0.0, 0.95, 0.0))).normalized()
	_refill_and_clear_cd(game)
	game.player.update_mouse_aim(aim_pt4)
	game.player.face_aim(aim_dir4)
	game.use_gu(1) # Moon Blade downward cast
	game.melee_cooldown = 0.0
	game.perform_melee_combo() # Sword-flight punch + ground impact VFX
	for _f4 in range(3):
		game.player.update_mouse_aim(aim_pt4)
		game.player.face_aim(aim_dir4)
		await _step_frames(1)
	ok = ok and await _capture_png(out_dir, "shot_4_sword_flight_combat.png")

	# Shot 5: Wing-flight elevated view performing downward attack & skill cast
	game.use_gu(4) # land sword
	await _step_frames(40)
	_refill_and_clear_cd(game)
	game.player.global_position = Vector3(combat_center.x + 2.0, combat_center.y, combat_center.z + 2.8)
	game.use_gu(5) # canh_duc wing flight
	await _step_frames(65)
	if boar_boss != null:
		boar_boss.global_position = combat_center
		boar_boss.velocity = Vector3.ZERO
		boar_boss.hp = boar_boss.max_hp
		boar_boss.state = "patrol"
	game.player.global_position = Vector3(combat_center.x + 1.8, combat_center.y + 5.10, combat_center.z + 2.8)
	game._snap_camera_to_player()
	await _step_frames(6)
	var aim_pt5: Vector3 = combat_center + Vector3(0.0, 0.75, 0.0)
	var aim_dir5: Vector3 = (aim_pt5 - (game.player.global_position + Vector3(0.0, 0.95, 0.0))).normalized()
	_refill_and_clear_cd(game)
	game.player.update_mouse_aim(aim_pt5)
	game.player.face_aim(aim_dir5)
	game.use_gu(6) # Hoa Tien downward cast + cast animation
	game.player.action("cast", true)
	for _f5 in range(3):
		game.player.update_mouse_aim(aim_pt5)
		game.player.face_aim(aim_dir5)
		await _step_frames(1)
	ok = ok and await _capture_png(out_dir, "shot_5_wing_flight_cast.png")

	game.queue_free()
	await process_frame
	_restore_save()
	quit(0 if ok else 1)
