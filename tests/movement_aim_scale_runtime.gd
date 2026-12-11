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

	# 7. Verify building side/front wall collision (ground and wings)
	var building_area: AreaView021 = game.area
	var temp_area: AreaView021 = null
	if building_area == null or building_area.map_id != "co_nguyet_trai":
		temp_area = AreaView021.new()
		if temp_area.load_map("co_nguyet_trai"):
			building_area = temp_area
	if building_area == null:
		errors.append("Area missing for building collision check")
	else:
		var checked_buildings: int = 0
		for b in building_area.buildings:
			var bid: String = str(b.get("id", ""))
			if bid in ["academy", "home_9_10"]:
				checked_buildings += 1
				var center: Vector2 = building_area.tile_world(Vector2i(int(b.get("x", 0)), int(b.get("y", 0))))
				var side_wall: Vector2 = center + (Vector2(140.0, 0.0) if bid == "academy" else Vector2(110.0, 10.0))
				var front_wall: Vector2 = building_area.tile_world(Vector2i(int(b.get("x", 0)) + 1, int(b.get("y", 0)) + 1))
				if building_area.is_walkable_world(side_wall, "ground"):
					errors.append("Building side wall walkable on ground: " + bid)
				if building_area.is_walkable_world(front_wall, "ground"):
					errors.append("Building front wall walkable on ground: " + bid)
				if building_area.is_walkable_world(side_wall, "wings"):
					errors.append("Building side wall walkable on wings: " + bid)
		if checked_buildings < 2:
			errors.append("Expected academy and home_9_10 in starting area buildings")
	if temp_area != null:
		temp_area.queue_free()

	# 8. Verify 360-degree wings anchor and scale sync
	if p != null and p.mobility_visual != null:
		var prev_mode: String = game.mobility.mode
		var prev_alt: float = game.mobility.altitude
		game.mobility.mode = "wings"
		game.mobility.altitude = 36.0
		p.mouse_aim_enabled = true
		for i in range(16):
			var angle: float = float(i) * TAU / 16.0
			var dir: Vector2 = Vector2(cos(angle), sin(angle))
			p.update_mouse_aim(p.global_position + dir * 120.0)
			await physics_frame
			if p.mobility_visual.scale != p.sprite.scale:
				errors.append("Wing back scale out of sync at step %d" % i)
				break
			if p.wing_front != null and p.wing_front.scale != p.sprite.scale:
				errors.append("Wing front scale out of sync at step %d" % i)
				break
			if absf(p.mobility_visual.visual.offset.x) > 10.0:
				errors.append("Wing offset.x snapped too far at step %d: %s" % [i, str(p.mobility_visual.visual.offset.x)])
				break
		game.mobility.mode = prev_mode
		game.mobility.altitude = prev_alt
		await physics_frame

	# 9. Verify enemies (wolf, boss, boar) have ground contact shadow nodes
	for active_enemy in game.active_enemies:
		if active_enemy.get_node_or_null("shadow") == null or active_enemy.shadow == null:
			errors.append("Active enemy missing shadow node")
	var wolf_test: Enemy021 = Enemy021.new()
	wolf_test.initialize({"id": "test_wolf", "kind": "wolf", "x": 38, "y": 42, "hp": 20}, game.area, game)
	game.actors_root.add_child(wolf_test)
	var boar_test: Boar0221 = Boar0221.new()
	boar_test.initialize({"id": "test_boar", "kind": "boar", "x": 38, "y": 42, "hp": 58}, game.area, game)
	game.actors_root.add_child(boar_test)
	await process_frame
	if wolf_test.shadow == null or wolf_test.get_node_or_null("shadow") == null:
		errors.append("Wolf Enemy021 missing shadow node")
	if boar_test.shadow == null or boar_test.get_node_or_null("shadow") == null:
		errors.append("Boar Boar0221 missing shadow node")
	wolf_test.queue_free()
	boar_test.queue_free()

	if errors.is_empty():
		print("PASS movement/aim360/scale/map runtime checks")
	else:
		for msg in errors:
			push_error(msg)
	quit(0 if errors.is_empty() else 1)
