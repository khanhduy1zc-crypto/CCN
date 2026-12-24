extends SceneTree

# Run ONLY in an installed Godot 4 editor/runtime:
# godot --headless --path . --script res://tests/runtime_smoke.gd
# Intentionally does not write saves or alter player progress.
func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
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
	if game.player == null or game.area == null or game.hud == null:
		errors.append("Player, Area, or HUD missing")
	else:
		for direction in ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]:
			game.player.sprite.play_state("walk", direction)
			if game.player.sprite.animation != "walk_%s" % direction:
				errors.append("Wrong animation: " + direction)
		if game.hud.minimap == null:
			errors.append("Minimap missing")
		if game.save_data.cultivation == null:
			errors.append("Cultivation missing")
		if game.area.map_id != "co_nguyet_trai" and game.area.map_id not in ["ngoai_trai", "nui_thanh_mao", "duoi_chan_nui", "dam_nguyet_quang"]:
			errors.append("Area unknown")
	for sprite_name in ["herb", "hide", "meat", "ore", "material", "fang"]:
		if not ResourceLoader.exists("res://assets/world_pickups/%s.png" % sprite_name):
			errors.append("World pickup sprite missing: " + sprite_name)
	if errors.is_empty():
		print("PASS v0.22 runtime smoke: world, HUD, 8 animation names, pickups")
	else:
		for problem in errors:
			push_error(problem)
	quit(0 if errors.is_empty() else 1)
