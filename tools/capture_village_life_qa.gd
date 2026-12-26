extends SceneTree

# Runtime QA captures of the living Cổ Nguyệt village at the real 1280x720
# gameplay camera: academy courtyard, plaza market stalls, tea/jar corners.
# Usage: godot --path . --script res://tools/capture_village_life_qa.gd -- --out-dir=<dir>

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

func _capture_png(out_dir: String, filename: String) -> bool:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null or img.is_empty():
		push_error("capture_village_life_qa: empty viewport image for " + filename)
		return false
	var target_path: String = out_dir.path_join(filename)
	var err: Error = img.save_png(target_path)
	if err != OK:
		push_error("capture_village_life_qa: failed to save %s (err=%d)" % [target_path, err])
		return false
	print("CAPTURED ", target_path, " (", img.get_width(), "x", img.get_height(), ")")
	return true

func _pose(game: Node, x: float, z: float, zoom: float) -> void:
	game._camera_zoom = zoom
	game.player.global_position = Vector3(x, game.world.get_walkable_height(x, z), z)
	game.player.face_aim(Vector3(0.0, 0.0, -1.0))
	game._snap_camera_to_player()

func _run_capture() -> void:
	var out_dir: String = _resolve_out_dir()
	var mk_err: Error = DirAccess.make_dir_recursive_absolute(out_dir)
	if mk_err != OK and not DirAccess.dir_exists_absolute(out_dir):
		push_error("capture_village_life_qa: could not create out_dir: " + out_dir)
		quit(1)
		return
	_backup_save()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	root.size = Vector2i(1280, 720)
	var main_scene: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	if main_scene == null:
		push_error("capture_village_life_qa: Main.tscn missing")
		_restore_save()
		quit(1)
		return
	var game: Node = main_scene.instantiate()
	root.add_child(game)
	await _step_frames(6)
	game.hud.close_modal()
	# Let smoke, chickens, motes and wandering NPCs settle into life.
	await _step_frames(36)

	var ok: bool = true
	# Shot 1: academy courtyard, lantern string, banners, chatting students.
	_pose(game, 0.0, 35.0, 1.16)
	for npc in game.active_npcs:
		if str(npc.npc_info.get("id", "")) in ["student_a", "elder"]:
			npc._speech_timer = 0.01
	await _step_frames(10)
	ok = ok and await _capture_png(out_dir, "village_1_academy.png")

	# Shot 2: plaza market stalls facing the camera, vendors and customers.
	_pose(game, 0.0, 53.5, 1.16)
	for npc in game.active_npcs:
		if str(npc.npc_info.get("id", "")) in ["herb_vendor", "gufood_vendor"]:
			npc._speech_timer = 0.01
	await _step_frames(10)
	ok = ok and await _capture_png(out_dir, "village_2_plaza_market.png")

	# Shot 3: tea corner and water jars flanking the plaza's north side.
	_pose(game, 1.5, 45.5, 1.08)
	for npc in game.active_npcs:
		if str(npc.npc_info.get("id", "")) in ["tea_guest", "chicken_granny"]:
			npc._speech_timer = 0.01
	await _step_frames(10)
	ok = ok and await _capture_png(out_dir, "village_3_tea_jars.png")

	# Shot 4: south village well, water carrier, chopping block, tea lane.
	_pose(game, -4.2, 65.8, 1.16)
	for npc in game.active_npcs:
		if str(npc.npc_info.get("id", "")) in ["water_carrier", "villager_2"]:
			npc._speech_timer = 0.01
	await _step_frames(10)
	ok = ok and await _capture_png(out_dir, "village_4_south_well.png")

	# Shot 5: shrine incense and herb rack on the plaza's west side.
	_pose(game, -6.8, 45.2, 1.12)
	for npc in game.active_npcs:
		if str(npc.npc_info.get("id", "")) in ["villager_4", "chicken_granny"]:
			npc._speech_timer = 0.01
	await _step_frames(10)
	ok = ok and await _capture_png(out_dir, "village_5_shrine_incense.png")

	game.queue_free()
	await process_frame
	_restore_save()
	quit(0 if ok else 1)
