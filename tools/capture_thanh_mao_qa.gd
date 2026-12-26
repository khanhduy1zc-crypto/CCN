extends SceneTree

# Runtime screenshots of the Thanh Mao Son expansion at the real gameplay
# camera (1280x720). Run under a virtual display, not --headless:
#   xvfb-run Godot --path . --resolution 1280x720 \
#       --script res://tools/capture_thanh_mao_qa.gd -- --out-dir=<dir>

func _initialize() -> void:
	call_deferred("_run_capture")

func _out_dir() -> String:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i].begins_with("--out-dir="):
			return args[i].substr("--out-dir=".length())
		if args[i] == "--out-dir" and i + 1 < args.size():
			return args[i + 1]
	return ProjectSettings.globalize_path("res://docs/runtime_screenshots/thanh_mao_expansion")

func _run_capture() -> void:
	var out_dir: String = _out_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	if main_scene == null:
		push_error("Main.tscn missing")
		quit(1)
		return
	var game: Node = main_scene.instantiate()
	root.add_child(game)
	for _i in range(20):
		await process_frame
	for enemy in game.active_enemies:
		enemy.visible = false
		enemy.set_physics_process(false)
	var shots: Array = [
		["01_trailhead_signpost.png", Vector2(-1.0, -29.0)],
		["02_moon_pond_bamboo.png", Vector2(0.5, -37.5)],
		["03_rock_cave.png", Vector2(11.0, -52.0)],
		["04_ruined_dais_grove.png", Vector2(-23.5, -47.0)],
	]
	var failed: bool = false
	for shot in shots:
		var at: Vector2 = shot[1]
		var ground_y: float = game.world.get_walkable_height(at.x, at.y)
		game.player.global_position = Vector3(at.x, ground_y + 0.05, at.y)
		game.player.velocity = Vector3.ZERO
		game.camera.global_position = game.player.global_position + Vector3(0.0, 12.8, 12.2)
		game.camera.look_at(game.player.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP)
		for _i in range(18):
			await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		if img == null or img.is_empty():
			push_error("Empty capture: " + str(shot[0]))
			failed = true
			continue
		var target: String = out_dir.path_join(str(shot[0]))
		if img.save_png(target) != OK:
			push_error("Failed to save: " + target)
			failed = true
		else:
			print("CAPTURED ", target, " (", img.get_width(), "x", img.get_height(), ")")
	quit(1 if failed else 0)
