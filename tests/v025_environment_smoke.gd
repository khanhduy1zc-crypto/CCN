extends SceneTree
# Requires an installed Godot 4 runtime. This file is NOT executed during packaging.
# Run from project root: godot --headless --path . --script res://tests/v025_environment_smoke.gd

func _initialize() -> void:
	call_deferred("_run_check")

func _run_check() -> void:
	var game_scene: PackedScene = load("res://scenes/Main.tscn")
	if game_scene == null:
		printerr("FAIL: Main scene cannot be loaded")
		quit(1)
		return
	var game: Node = game_scene.instantiate()
	root.add_child(game)
	await process_frame
	var active_area: Variant = game.get("area")
	if active_area == null:
		printerr("FAIL: Game has no active area after loading")
		quit(1)
		return
	for area_id in ["co_nguyet_trai", "ngoai_trai", "nui_thanh_mao", "duoi_chan_nui", "dam_nguyet_quang"]:
		game._open_area(area_id, "start", true)
		await process_frame
		active_area = game.get("area")
		if active_area == null or active_area.map_id != area_id:
			printerr("FAIL: failed to switch into " + area_id)
			quit(1)
			return
		var chunks: Array = active_area.chunks
		if chunks.is_empty():
			printerr("FAIL: area has no terrain chunks: " + area_id)
			quit(1)
			return
		for chunk in chunks:
			if chunk.terrain_bake == null:
				printerr("FAIL: missing prebaked terrain texture in " + area_id)
				quit(1)
				return
		print("PASS terrain runtime: ", area_id, " / ", chunks.size(), " chunks")
	print("PASS v0.25 RC1 terrain smoke (does not replace visual gameplay QA)")
	game.queue_free()
	quit(0)
