extends SceneTree
## Capture a real 1280x720 runtime screenshot of the game (not a composite).
## Run under Xvfb:
##   xvfb-run -a godot --path . --rendering-driver opengl3 \
##     --resolution 1280x720 --script res://tools/capture_runtime_screenshot.gd

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: PackedScene = load("res://scenes/Main.tscn")
	var game = scene.instantiate()
	root.add_child(game)
	# Let the area, NPCs and HUD settle.
	for i in range(60):
		await process_frame
	# Move the hero into open ground so the sample sprite is not hidden
	# behind NPC name pills in the starting crowd.
	if game.get("player") != null:
		game.player.position += Vector2(-300, 210)
		game.player.mouse_aim_enabled = false
		game.player.facing = Vector2.DOWN
		game.player.aim_facing = Vector2.DOWN
		game.player.move_facing = Vector2.DOWN
	for i in range(45):
		if game.get("player") != null:
			game.player.mouse_aim_enabled = false
			game.player.facing = Vector2.DOWN
			game.player.aim_facing = Vector2.DOWN
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	print("CAPTURE ", img.get_size())
	img.save_png("res://docs/Stage4_Actors_3D_Runtime_1280x720.png")
	quit()
