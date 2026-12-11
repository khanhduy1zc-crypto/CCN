extends SceneTree

# Run on a machine with Godot 4.x:
# godot --headless --path . --script res://tests/v0241_runtime.gd
# This is a *real engine* smoke check, intentionally not claimed as run here.

func _initialize() -> void:
	call_deferred("_smoke")

func _smoke() -> void:
	var scene: PackedScene = load("res://scenes/Main.tscn")
	if scene == null:
		push_error("v0241: Main.tscn could not be loaded")
		quit(1)
		return
	var game: Node = scene.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	var failed: bool = false
	for atlas_path in [
		"res://assets/v024/hero_walk_8dir.png",
		"res://assets/v024/npc_elder_walk_8dir.png",
		"res://assets/v024/mobility_sword_idle_8dir.png",
		"res://assets/v024/mobility_wings_idle_8dir.png",
		"res://assets/terrain_v0241/grass_00.png",
		"res://assets/terrain_v0241/road_00.png"
	]:
		if not ResourceLoader.exists(atlas_path):
			push_error("v0241 missing: " + atlas_path)
			failed = true
	if game.get_node_or_null("Terrain") == null:
		push_error("v0241 Terrain node missing")
		failed = true
	if game.get_node_or_null("ActorsAndObjects") == null:
		push_error("v0241 actor layer missing")
		failed = true
	print("v0241 engine smoke: ", "FAIL" if failed else "PASS (scene loaded, 2 frames processed)")
	game.queue_free()
	quit(1 if failed else 0)
