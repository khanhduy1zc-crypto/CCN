extends SceneTree
# Godot-only smoke verification. DO NOT claim this ran outside the Godot engine.
# Run: godot --headless --path . --script res://tests/v0224_runtime.gd
const DIRECTIONS: Array[String] = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var fail: int = 0
	var actor: DirectionSprite021 = DirectionSprite021.new()
	root.add_child(actor)
	actor.setup_character()
	for state in ["idle", "walk", "run", "punch", "kick", "cast", "hit", "death"]:
		for direction in DIRECTIONS:
			var anim: String = "%s_%s" % [state,direction]
			if not actor.sprite_frames.has_animation(anim):
				push_error("v0224 MISSING: " + anim)
				fail += 1
				continue
			if actor.sprite_frames.get_frame_count(anim) != 6:
				push_error("v0224 WRONG FRAME COUNT: " + anim)
				fail += 1
			actor.play_state(state,direction)
			if actor.animation != anim:
				push_error("v0224 FACING FAIL: " + anim)
				fail += 1
	var player_scene: PackedScene = load("res://scenes/Main.tscn")
	if player_scene == null:
		push_error("v0224 could not load Main scene")
		fail += 1
	else:
		var game: Node = player_scene.instantiate()
		root.add_child(game)
		await process_frame
		if game.get("player") == null:
			push_error("v0224 Player missing in game scene")
			fail += 1
		else:
			var sprite: DirectionSprite021 = game.player.sprite
			var text: Texture2D = sprite.sprite_frames.get_frame_texture("walk_W",2)
			var is_new_asset: bool = text is AtlasTexture
			if is_new_asset:
				is_new_asset = "assets/production/hero_walk_8dir.png" in (text as AtlasTexture).atlas.resource_path
			if not is_new_asset:
				push_error("v0224 Player still displays concept/world_models path")
				fail += 1
		game.queue_free()
	actor.queue_free()
	await process_frame
	print("v0224 Godot runtime tests: ","PASS" if fail == 0 else "FAILED", " violations=",fail)
	quit(0 if fail==0 else 1)
