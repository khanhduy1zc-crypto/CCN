extends SceneTree

# Stage 4 actor polish: layered shadows, name pill fade, mob HP bar state,
# hit flash preserving boss tint, player facing cue. Visual layer only.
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
		if p.shadow == null or not (p.shadow is ActorGroundShadow):
			errors.append("Player shadow is not ActorGroundShadow")
		elif p.shadow.name != "shadow":
			errors.append("Player shadow node name changed")
		# Facing cue follows aim on the ground and hides while airborne.
		p.update_mouse_aim(p.global_position + Vector2(120.0, 40.0))
		await physics_frame
		if not p._facing_cue_visible:
			errors.append("Facing cue not visible on ground")
		if p._facing_cue_dir.distance_to(p.facing) > 0.05:
			errors.append("Facing cue direction does not track aim")

	if game.active_npcs.is_empty():
		errors.append("No NPCs spawned in starting area")
	else:
		var npc: Npc021 = game.active_npcs[0]
		if npc.shadow == null or not (npc.shadow is ActorGroundShadow):
			errors.append("NPC shadow is not ActorGroundShadow")
		if npc.name_display == null:
			errors.append("NPC name display missing")
		elif npc.name_display.get_theme_stylebox("normal") == null:
			errors.append("NPC name pill stylebox missing")

	# Wolf: HP bar appears once damaged; hit flash tints then restores.
	var wolf: Enemy021 = Enemy021.new()
	wolf.initialize({"id": "stage4_wolf", "kind": "wolf", "x": 38, "y": 42, "hp": 20}, game.area, game)
	game.actors_root.add_child(wolf)
	await process_frame
	wolf.position = p.global_position + Vector2(700.0, 0.0)
	wolf.state = "patrol"
	if wolf.shadow == null or wolf.get_node_or_null("shadow") == null:
		errors.append("Wolf shadow node missing")
	if wolf._hp_bar_wanted():
		errors.append("Full-HP patrol wolf should not show HP bar yet")
	wolf.take_hit(5.0)
	if not wolf._hp_bar_wanted():
		errors.append("Damaged wolf should show HP bar")
	if wolf.sprite.modulate == wolf._base_modulate:
		errors.append("Hit flash did not tint wolf sprite")
	for _i in range(20):
		await physics_frame
	if wolf.sprite.modulate != wolf._base_modulate:
		errors.append("Hit flash did not restore wolf tint: %s" % str(wolf.sprite.modulate))
	wolf.queue_free()

	# Boss tint survives the flash; concealed boar hides label and bar.
	var boss: Enemy021 = Enemy021.new()
	boss.initialize({"id": "stage4_boss", "kind": "boss", "x": 40, "y": 42, "hp": 200}, game.area, game)
	game.actors_root.add_child(boss)
	await process_frame
	boss.position = p.global_position + Vector2(300.0, 0.0)
	var boss_tint: Color = boss.sprite.modulate
	boss.take_hit(10.0)
	for _i in range(20):
		await physics_frame
	if boss.sprite.modulate != boss_tint:
		errors.append("Boss tint not restored after hit flash")
	if not boss._hp_bar_wanted():
		errors.append("Boss should always show HP bar")
	boss.queue_free()

	var boar: Boar0221 = Boar0221.new()
	boar.initialize({"id": "stage4_boar", "kind": "boar", "x": 42, "y": 42, "hp": 58, "concealed": true}, game.area, game)
	game.actors_root.add_child(boar)
	await process_frame
	boar.position = p.global_position + Vector2(700.0, 120.0)
	boar.revealed = false
	boar._apply_visibility()
	if boar.revealed:
		errors.append("Concealed boar should start unrevealed")
	if boar.hp_label.visible:
		errors.append("Concealed boar HP label should be hidden")
	if boar.shadow == null or boar.shadow.radius_x < 30.0:
		errors.append("Boar shadow should be wider than wolf shadow")
	boar.queue_free()

	if errors.is_empty():
		print("PASS stage4 actor polish runtime checks")
	else:
		for msg in errors:
			push_error(msg)
	quit(0 if errors.is_empty() else 1)
