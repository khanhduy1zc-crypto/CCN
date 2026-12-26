extends SceneTree

# Runtime QA captures for loop-2 Gu VFX at the real gameplay camera:
# Nguyet Quang flight, Song Nguyet twins, cultivation aura, wing trail.
# Usage: godot --path . --script res://tools/capture_loop2_vfx_qa.gd -- --out-dir=<dir>

const Fx: GDScript = preload("res://world3d/gu_vfx_3d.gd")

var game: Node

func _initialize() -> void:
	call_deferred("_run_capture")

func _out_dir() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out-dir="):
			return arg.substr("--out-dir=".length())
	return OS.get_user_data_dir().path_join("loop2_vfx")

func _frames(count: int) -> void:
	for _i in range(count):
		await physics_frame
		await process_frame

func _shot(out_dir: String, filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null or img.is_empty() or img.save_png(out_dir.path_join(filename)) != OK:
		push_error("capture_loop2_vfx_qa: failed " + filename)
	else:
		print("CAPTURED ", filename, " ", img.get_width(), "x", img.get_height())

func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func _refill() -> void:
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	game.save_data.inventory.cooldown_until.clear()
	game.toast_throttle = 0.0

func _pose() -> void:
	game.player.global_position = Vector3(36.0, game.world.get_walkable_height(36.0, 22.0), 22.0)
	game.player.face_aim(Vector3.RIGHT)
	game._snap_camera_to_player()

func _run_capture() -> void:
	var out_dir: String = _out_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	game = main_scene.instantiate()
	game.save_data.save_path = "user://qa-loop2-vfx-%d.json" % OS.get_process_id()
	root.add_child(game)
	await _frames(3)
	game.hud.touch_mode = true
	game.hud.close_modal()
	for enemy in game.active_enemies:
		enemy.set_physics_process(false)
		enemy.global_position += Vector3(60.0, 0.0, 60.0)
	if not game.save_data.cultivation.awakened:
		game.save_data.cultivation.awaken()
	game.save_data.cultivation.rank = 3
	game.save_data.cultivation.stage = 0
	var skills: Array[String] = ["nguyet_quang", "song_nguyet", "canh_duc", "kiem_don"]
	for i in range(skills.size()):
		game.save_data.inventory.obtain_gu(skills[i])
		game.save_data.inventory.equip(skills[i], i, game.gu_system.database)

	# 1. Nguyet Quang blade mid-flight with its trail.
	_pose()
	_refill()
	await _frames(2)
	Engine.time_scale = 0.12
	game.use_gu(0)
	await _frames(10)
	await _shot(out_dir, "shot_1_nguyet_quang.png")
	Engine.time_scale = 1.0
	await _frames(28)

	# 2. Song Nguyet twin blades separating.
	_pose()
	_refill()
	await _frames(2)
	Engine.time_scale = 0.12
	game.use_gu(1)
	await _frames(10)
	await _shot(out_dir, "shot_2_song_nguyet.png")
	Engine.time_scale = 1.0
	await _frames(28)

	# 3. Moon impact burst on open ground ahead of the player.
	_pose()
	await _frames(2)
	var hit: Vector3 = game.player.global_position + Vector3(3.2, 0.85, 0.0)
	Engine.time_scale = 0.12
	Fx.spawn(game.actors_root, hit, "moon_impact", Vector3.RIGHT, false, game.world.get_terrain_height(hit.x, hit.z))
	await _frames(8)
	await _shot(out_dir, "shot_3_moon_impact.png")
	Engine.time_scale = 1.0
	await _frames(24)

	# 4. Cultivation aura while absorbing (two staggered spawns, as in game).
	_pose()
	await _frames(2)
	Engine.time_scale = 0.25
	game.save_data.cultivation.absorbing = true
	Fx.spawn(game.actors_root, game.player.global_position + Vector3(0.0, 0.8, 0.0), "cultivation_aura")
	await _frames(6)
	Fx.spawn(game.actors_root, game.player.global_position + Vector3(0.0, 0.8, 0.0), "cultivation_aura")
	await _frames(4)
	await _shot(out_dir, "shot_4_cultivation.png")
	game.save_data.cultivation.absorbing = false
	Engine.time_scale = 1.0
	await _frames(30)

	# 5. Wing flight trail while really moving.
	_pose()
	_refill()
	await _frames(2)
	game.use_gu(2)
	await _frames(14)
	_key(KEY_D, true)
	await _frames(22)
	await _shot(out_dir, "shot_5_wing_trail.png")
	_key(KEY_D, false)
	game.use_gu(2)
	Engine.time_scale = 1.0
	await _frames(28)

	# 6. Sword flight trail while really moving.
	_pose()
	_refill()
	await _frames(2)
	game.use_gu(3)
	await _frames(14)
	_key(KEY_D, true)
	await _frames(22)
	await _shot(out_dir, "shot_6_sword_trail.png")
	_key(KEY_D, false)
	quit(0)
