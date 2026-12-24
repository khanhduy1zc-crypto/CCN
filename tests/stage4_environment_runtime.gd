extends SceneTree

# Stage 4: Dam Nguyet Quang connection, collision, pathing, minimap, props.
# Run: godot --headless --path . --script res://tests/stage4_environment_runtime.gd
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
	# Enter the new area the way the east exit of ngoai_trai does.
	game._open_area("ngoai_trai", "from_east", true)
	await process_frame
	if game.area.map_id != "ngoai_trai":
		errors.append("ngoai_trai failed to open")
	elif not game.area.is_walkable_world(game.player.position):
		errors.append("from_east spawn is not walkable")
	var door: Dictionary = game.area.exit_for("east")
	if str(door.get("to", "")) != "dam_nguyet_quang":
		errors.append("ngoai_trai east exit does not lead to dam_nguyet_quang")
	game._open_area("dam_nguyet_quang", "from_west", true)
	await process_frame
	await physics_frame
	if game.area.map_id != "dam_nguyet_quang":
		errors.append("dam_nguyet_quang failed to open")
		_report(errors)
		return
	if not game.area.is_walkable_world(game.player.position):
		errors.append("dam spawn is not walkable")
	if game.hud.minimap.previous_area != "dam_nguyet_quang":
		game.hud.minimap.refresh_area()
	if game.hud.minimap.previous_area != "dam_nguyet_quang":
		errors.append("minimap did not refresh to dam_nguyet_quang")
	if game.hud.minimap.exit_edges.is_empty():
		errors.append("minimap has no exit markers for dam_nguyet_quang")
	if game.active_npcs.size() < 3:
		errors.append("expected at least 3 NPCs in dam_nguyet_quang")
	if game.active_enemies.size() < 5:
		errors.append("expected at least 5 enemies in dam_nguyet_quang")
	if game.active_pickups.size() < 10:
		errors.append("expected resource pickups in dam_nguyet_quang")
	for chunk in game.area.chunks:
		# Baked chunks are preferred; text-only checkouts fall back to tiles.
		if chunk.terrain_bake == null and game.area.tile_texture(chunk.from_cell) == null:
			errors.append("no terrain chunk or tile fallback in dam_nguyet_quang")
			break
	# Pond water blocks ground movement, aerial traversal may cross it.
	var pond_cell: Vector2i = Vector2i(42, 22)
	if game.area.is_walkable_tile(pond_cell, "ground"):
		errors.append("pond water should block ground movement")
	if not game.area.is_walkable_tile(pond_cell, "wings"):
		errors.append("pond water should allow aerial traversal")
	# Causeway path: entrance -> island pavilion front.
	var island: Vector2 = game.area.tile_world(Vector2i(42, 30))
	var path: PackedVector2Array = game.area.find_path(game.player.position, island)
	if path.is_empty():
		errors.append("no path from entrance across causeway to island")
	# East slope shrine reachable on foot too.
	var shrine: Vector2 = game.area.tile_world(Vector2i(66, 20))
	if game.area.find_path(game.player.position, shrine).is_empty():
		errors.append("no path from entrance to east slope shrine")
	for prop in ["nguyet_dinh", "den_da", "lau_say", "nguyet_thach", "bien_chi"]:
		if game.area.texture_for_name(prop) == null:
			errors.append("stage4 prop texture missing: " + prop)
	var back: Dictionary = game.area.exit_for("west")
	if str(back.get("to", "")) != "ngoai_trai":
		errors.append("dam west exit does not return to ngoai_trai")
	_report(errors)

func _report(errors: Array[String]) -> void:
	if errors.is_empty():
		print("PASS stage4 environment: dam_nguyet_quang connection, causeway path, pond collision, minimap, props")
	else:
		for problem in errors:
			push_error(problem)
	quit(0 if errors.is_empty() else 1)
