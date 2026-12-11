extends SceneTree

# Verifies 360-degree mouse aim, animation phase preservation on direction turn,
# NPC shadow/scale, and BiomeTint / AmbientMotes setup.
func _initialize() -> void:
	call_deferred("_run_checks")

func _run_checks() -> void:
	var errors: Array[String] = []
	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	if main_scene == null:
		push_error("Main scene missing")
		quit(1)
		return
	var game: Node = main_scene.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame

	var p: Player021 = game.player
	if p == null:
		errors.append("Player missing")
	else:
		# 1. Verify 360-degree mouse aim updates facing smoothly
		p.mouse_aim_enabled = true
		p.update_mouse_aim(p.global_position + Vector2(120.0, -50.0))
		await physics_frame
		if absf(p.facing.angle_to(Vector2(120.0, -50.0).normalized())) > 0.05:
			errors.append("Player facing did not track 360-degree mouse aim")

		# 2. Verify animation phase is preserved when turning directions mid-walk
		p.sprite.play_state("walk", "S")
		p.sprite.frame = 3
		p.sprite.frame_progress = 0.4
		p.sprite.play_state("walk", "SE")
		if p.sprite.animation != "walk_SE":
			errors.append("Animation did not switch to walk_SE")
		elif p.sprite.frame != 3:
			errors.append("Animation frame reset on direction turn (expected 3, got %d)" % p.sprite.frame)

		# 3. Verify shadow, refined actor scale, and combat animation speeds
		if p.shadow == null:
			errors.append("Player ground shadow missing")
		if p.ACTOR_SCALE != Vector2(0.90, 0.90):
			errors.append("Unexpected ACTOR_SCALE")
		if p.sprite.sprite_frames.get_animation_speed("punch_S") != 16.0:
			errors.append("Expected punch_S speed 16.0, got %s" % str(p.sprite.sprite_frames.get_animation_speed("punch_S")))
		if p.sprite.sprite_frames.get_animation_speed("kick_S") != 16.0:
			errors.append("Expected kick_S speed 16.0, got %s" % str(p.sprite.sprite_frames.get_animation_speed("kick_S")))

	# 4. Verify NPC scale & shadow
	if game.active_npcs.is_empty():
		errors.append("No NPCs spawned in starting area")
	else:
		var npc: Npc021 = game.active_npcs[0]
		if npc.shadow == null:
			errors.append("NPC ground shadow missing")
		if npc.NPC_SCALE != Vector2(0.90, 0.90):
			errors.append("Unexpected NPC_SCALE")

	# 5. Verify 3-hit melee combo sequence: punch -> punch_2 -> kick -> punch
	var combo_seq: Array[String] = []
	for _i in range(4):
		game.melee_cooldown = 0.0
		combo_seq.append(game.perform_melee_combo())
		if p != null and absf(p.action_timer - 0.375) > 0.001:
			errors.append("Unexpected combo action_timer: %s" % str(p.action_timer))
	if combo_seq != ["punch", "punch_2", "kick", "punch"]:
		errors.append("Unexpected 3-hit melee combo sequence: " + str(combo_seq))
	if p != null:
		for _f in range(10):
			await physics_frame
		if p.action_timer >= 0.375 or p.action_timer <= 0.0:
			errors.append("Combo action_timer did not decay properly: %s" % str(p.action_timer))
		if p.sprite.scale.distance_to(p.ACTOR_SCALE) > 0.001:
			errors.append("Sprite scale did not ease back to ACTOR_SCALE: %s" % str(p.sprite.scale))
		p.action("cast", true)
		if absf(p.action_timer - 0.55) > 0.001:
			errors.append("Unexpected cast action_timer: %s" % str(p.action_timer))

	# 6. Verify map atmosphere nodes
	if game.get_node_or_null("BiomeTint") == null:
		errors.append("BiomeTint CanvasModulate missing")
	if game.camera.get_node_or_null("AmbientMotes") == null:
		errors.append("AmbientMotes CPUParticles2D missing")

	if errors.is_empty():
		print("PASS movement/aim360/scale/map runtime checks")
	else:
		for msg in errors:
			push_error(msg)
	quit(0 if errors.is_empty() else 1)
