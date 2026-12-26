extends SceneTree

# Real runtime screenshots for the old-base environment upgrade.
# Run windowed (Xvfb is fine), NOT --headless:
#   godot --path . --resolution 1280x720 --script res://tests/old_env_capture.gd
# Writes docs/runtime_screenshots/old_env_<map>.png at 1280x720.

const SHOTS: Array = [
	["co_nguyet_trai", Vector2i(38, 44), "old_env_co_nguyet_trai.png"],
	["ngoai_trai", Vector2i(60, 40), "old_env_ngoai_trai.png"],
	["ngoai_trai", Vector2i(16, 20), "old_env_pickup_rare.png"],
	["duoi_chan_nui", Vector2i(36, 41), "old_env_duoi_chan_nui.png"],
	["nui_thanh_mao", Vector2i(70, 39), "old_env_nui_thanh_mao.png"]
]

func _initialize() -> void:
	call_deferred("run_capture")

func run_capture() -> void:
	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	if main_scene == null:
		push_error("Main scene missing")
		quit(1)
		return
	var game: Node = main_scene.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	var failures: int = 0
	for shot in SHOTS:
		var map_id: String = str(shot[0])
		var cell: Vector2i = shot[1]
		game._open_area(map_id, "start", true)
		await process_frame
		var props: Array = game.area.map_data.get("objects", {}).get("props", [])
		var rare_count: int = 0
		for pickup in game.active_pickups:
			if pickup.rare:
				rare_count += 1
		print("CAPTURE ", map_id, " props=", props.size(), " pickups=", game.active_pickups.size(), " rare=", rare_count)
		if props.is_empty():
			push_error("No props built for " + map_id)
			failures += 1
		var focus: Vector2 = game.area.tile_world(cell)
		game.player.position = focus
		game.camera.position = focus
		# Let chunk culling, motes and pickup halo animation settle.
		await create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		var out_path: String = "res://docs/runtime_screenshots/" + str(shot[2])
		var err: Error = image.save_png(out_path)
		print("SHOT ", out_path, " size=", image.get_size(), " err=", err)
		if err != OK or image.get_size() != Vector2i(1280, 720):
			failures += 1
	quit(0 if failures == 0 else 1)
