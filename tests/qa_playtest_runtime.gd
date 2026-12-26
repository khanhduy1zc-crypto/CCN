extends SceneTree

# Real-play QA session for the 3D build: walk, talk, awaken, bag, cast,
# sword/wing flight with direction changes, all 4 zones, boss, cavern.
# Headless (verify gate): logic checks only.
# Rendered (screenshots): xvfb-run godot --disable-render-loop --path . --script res://tests/qa_playtest_runtime.gd -- --out-dir=/abs/dir
# Uses an isolated save path; never touches the player's real progress.
var _errors: Array[String] = []
var _shots: Array[String] = []
var _out_dir: String = ""
var game: Node

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	print("QA %s: %s" % ["OK" if ok else "FAIL", message])
	if not ok:
		_errors.append(message)

func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func _tap(code: Key) -> void:
	_key(code, true)
	await physics_frame
	await process_frame
	_key(code, false)
	await physics_frame

func _hold(codes: Array, frames: int) -> Vector3:
	var before: Vector3 = game.player.global_position
	for code in codes:
		_key(code, true)
	for _i in range(frames):
		await physics_frame
	for code in codes:
		_key(code, false)
	await physics_frame
	return game.player.global_position - before

func _frames(count: int) -> void:
	for _i in range(count):
		await physics_frame
		await process_frame

func _resolve_out_dir() -> String:
	var env_dir: String = OS.get_environment("CCN_QA_OUT_DIR").strip_edges()
	if env_dir != "":
		return env_dir
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for idx in range(args.size()):
		if args[idx].begins_with("--out-dir="):
			return args[idx].substr("--out-dir=".length()).strip_edges()
		if args[idx] == "--out-dir" and idx + 1 < args.size():
			return args[idx + 1].strip_edges()
	return ""

func _shot(filename: String) -> void:
	if _out_dir == "" or DisplayServer.get_name() == "headless":
		return
	RenderingServer.force_draw()
	await process_frame
	var img: Image = root.get_texture().get_image()
	if img == null or img.is_empty():
		_check(false, "Screenshot empty: " + filename)
		return
	var path: String = _out_dir.path_join(filename)
	var err: Error = img.save_png(path)
	_check(err == OK and img.get_width() == 1280 and img.get_height() == 720,
		"Screenshot %s (%dx%d)" % [path, img.get_width(), img.get_height()])
	if err == OK:
		_shots.append(path)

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

func _boss(boss_id: String) -> Node3D:
	for enemy in game.active_enemies:
		if is_instance_valid(enemy) and str(enemy.spec.get("id", "")) == boss_id:
			return enemy
	return null

func _run() -> void:
	_out_dir = _resolve_out_dir()
	if _out_dir != "":
		DirAccess.make_dir_recursive_absolute(_out_dir)
	root.size = Vector2i(1280, 720)
	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	if main_scene == null:
		push_error("Main scene missing")
		quit(1)
		return
	game = main_scene.instantiate()
	game.save_data.save_path = "user://qa-playtest-%d.json" % OS.get_process_id()
	root.add_child(game)
	await _frames(6)
	game.hud.touch_mode = true
	game.hud.close_modal()
	await _frames(4)

	# 1. Spawn in village, walk north to the elder with a real held key.
	_check(str(game.world.get_zone_at(game.player.global_position).get("id", "")) == "co_nguyet_trai", "Spawn zone is co_nguyet_trai")
	await _shot("01_spawn_village.png")
	var walked: Vector3 = await _hold([KEY_W], 42)
	_check(walked.z < -2.0, "Walked north with W (delta %s)" % str(walked))

	# 2. Talk to NPC (elder / awakening dialog), then awaken.
	await _tap(KEY_E)
	await _frames(3)
	_check(game.dialog_open, "NPC dialog opened with E near elder")
	await _shot("02_npc_dialog.png")
	game.apply_dialog_choice("awaken")
	await _frames(3)
	_check(game.save_data.cultivation.awakened, "Awakening granted cultivation")
	_check(game.save_data.inventory.owned_gu.has("nguyet_quang"), "Awakening granted nguyet_quang")
	game.hud.close_modal()
	await _frames(3)
	_check(not game.dialog_open, "Dialog closed after awakening")

	# 3. Gu bag (Tui Co) open/close.
	game.hud.show_inventory()
	await _frames(3)
	_check(game.hud.inventory_open and game.dialog_open, "Gu bag opened")
	await _shot("03_gu_bag.png")
	game.hud.close_modal()
	await _frames(3)
	_check(not game.hud.inventory_open and not game.dialog_open, "Gu bag closed")

	# 4. Mobility QA loadout, ground movement + cast + melee in open ground.
	game.start_mobility_qa()
	game.hud.close_modal()
	await _frames(4)
	_refill()
	var ran: Vector3 = await _hold([KEY_D, KEY_SHIFT], 45)
	_check(ran.x > 2.5, "Ran east with D+Shift (delta %s)" % str(ran))
	game.player.face_aim(Vector3.RIGHT)
	_refill()
	game.use_gu(1)
	await _frames(6)
	_check(game.player.active_action == "cast" or game.save_data.inventory.cooldown_until.has("nguyet_quang"), "Cast nguyet_quang (slot 1)")
	await _shot("04_cast_moon.png")
	game.melee_cooldown = 0.0
	var melee_action: String = game.perform_melee_combo()
	await _frames(16)
	_check(melee_action == "punch", "Melee combo started (%s)" % melee_action)

	# 5. Sword flight: launch, fly east, change direction north, land.
	_teleport(36.0, 22.0)
	_refill()
	game.use_gu(4)
	await _frames(50)
	_check(game.mobility.active() and game.mobility.mode == "sword", "Sword flight active")
	_check(game.player.get_air_height() > 0.8, "Sword flight altitude %.2f" % game.player.get_air_height())
	var sword_east: Vector3 = await _hold([KEY_D], 40)
	_check(sword_east.x > 2.0, "Sword flight moved east (delta %s)" % str(sword_east))
	var sword_north: Vector3 = await _hold([KEY_W], 40)
	_check(sword_north.z < -2.0, "Sword flight changed direction north (delta %s)" % str(sword_north))
	await _shot("05_sword_flight.png")
	game.use_gu(4)
	await _frames(60)
	_check(not game.mobility.active() and game.player.get_air_height() < 0.6, "Sword flight landed")

	# 6. Wing flight: launch, fly north, change direction west, land.
	_teleport(36.0, 22.0)
	_refill()
	game.use_gu(5)
	await _frames(50)
	_check(game.mobility.active() and game.mobility.mode == "wings", "Wing flight active")
	_check(game.player.get_air_height() > 0.8, "Wing flight altitude %.2f" % game.player.get_air_height())
	var wing_north: Vector3 = await _hold([KEY_W], 40)
	_check(wing_north.z < -2.0, "Wing flight moved north (delta %s)" % str(wing_north))
	var wing_west: Vector3 = await _hold([KEY_A], 40)
	_check(wing_west.x < -2.0, "Wing flight changed direction west (delta %s)" % str(wing_west))
	await _shot("06_wing_flight.png")
	game.use_gu(5)
	await _frames(60)
	_check(not game.mobility.active() and game.player.get_air_height() < 0.6, "Wing flight landed")

	# 7. All 4 zones: arrive, walk a few steps, banner/zone id updates.
	var zones: Array = [
		["co_nguyet_trai", 0.0, 42.0, "07_zone_village.png"],
		["ngoai_trai", 64.0, 10.0, "08_zone_ngoai_trai.png"],
		["duoi_chan_nui", -52.0, -12.0, "09_zone_duoi_chan_nui.png"],
		["nui_thanh_mao", 0.0, -62.0, "10_zone_nui_thanh_mao.png"],
	]
	for zone in zones:
		_teleport(float(zone[1]), float(zone[2]))
		await _frames(5)
		await _hold([KEY_D], 18)
		await _frames(3)
		var zone_id: String = str(game.world.get_zone_at(game.player.global_position).get("id", ""))
		_check(zone_id == str(zone[0]) and game.world.map_id == str(zone[0]),
			"Zone %s (map_id=%s)" % [str(zone[0]), game.world.map_id])
		await _shot(str(zone[3]))

	# 8. Boss: boar king east. Approach, cast moon + melee, boss takes damage.
	var boss: Node3D = _boss("boss_thiet_bi_tru_vuong")
	_check(boss != null, "Boar boss spawned")
	if boss != null:
		_teleport(boss.global_position.x - 7.0, boss.global_position.z)
		await _frames(2)
		game.player.face_aim(boss.global_position - game.player.global_position)
		_check(game.get_active_boss() != null, "Boss HUD target acquired")
		var boss_hp: float = float(boss.hp)
		_refill()
		game.use_gu(1)
		await _frames(45)
		_check(float(boss.hp) < boss_hp, "Moon cast damaged boss (%.0f -> %.0f)" % [boss_hp, float(boss.hp)])
		await _shot("11_boss_boar.png")
		_teleport(boss.global_position.x - 1.8, boss.global_position.z)
		game.player.face_aim(Vector3.RIGHT)
		boss_hp = float(boss.hp)
		game.melee_cooldown = 0.0
		game.melee_combo_step = 0
		game.perform_melee_combo()
		await _frames(20)
		_check(float(boss.hp) < boss_hp, "Melee damaged boss (%.0f -> %.0f)" % [boss_hp, float(boss.hp)])

	# 9. Cavern world switch in/out (bonus area).
	_refill()
	game.apply_dialog_choice("enter_hoa_tuu")
	await _frames(8)
	game.hud.close_modal()
	_check(game.world.map_id == "bi_dong_hoa_tuu", "Entered Hoa Tuu cavern")
	await _shot("12_hoa_tuu_cavern.png")
	game.apply_dialog_choice("exit_hoa_tuu")
	await _frames(8)
	game.hud.close_modal()
	_check(game.world.map_id != "bi_dong_hoa_tuu" and game.world.allows_aerial(), "Exited cavern to open world")

	print("QA screenshots: %d" % _shots.size())
	for path in _shots:
		print("QA shot: " + path)
	if _errors.is_empty():
		print("PASS QA playtest runtime (walk/talk/bag/cast/flight/zones/boss/cavern)")
	else:
		for msg in _errors:
			push_error(msg)
	quit(0 if _errors.is_empty() else 1)
