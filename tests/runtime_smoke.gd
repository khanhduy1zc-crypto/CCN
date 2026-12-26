extends SceneTree

# Run ONLY in an installed Godot 4 editor/runtime:
# godot --headless --path . --script res://tests/runtime_smoke.gd
# 3D smoke: core nodes, 8-direction facing/movement, HUD, zones, pickups.
# Uses an isolated save path; never touches the player's real progress.
const DT := 1.0 / 60.0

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
	game.save_data.save_path = "user://qa-runtime-smoke-%d.json" % OS.get_process_id()
	root.add_child(game)
	await process_frame
	await physics_frame
	if game.player == null or game.world == null or game.area == null or game.hud == null or game.camera == null:
		errors.append("Player, World/Area, HUD, or Camera missing")
		_finish(errors)
		return
	if game.actors_root == null or not (game.actors_root is Node3D):
		errors.append("Actors root is not Node3D")
	if "sprite" in game.player:
		errors.append("Legacy 2D player.sprite still present on 3D player")
	if game.player.visual_root == null or game.player.rig.is_empty():
		errors.append("3D player rig/visual_root missing")
	if game.hud.minimap == null:
		errors.append("Minimap missing")
	if game.save_data.cultivation == null:
		errors.append("Cultivation missing")
	if game.area.map_id not in ["co_nguyet_trai", "ngoai_trai", "nui_thanh_mao", "duoi_chan_nui", "bi_dong_hoa_tuu"]:
		errors.append("Area unknown: " + str(game.area.map_id))
	if game.active_npcs.is_empty() or game.active_enemies.is_empty():
		errors.append("World actors not spawned (npcs=%d enemies=%d)" % [game.active_npcs.size(), game.active_enemies.size()])

	# 8-direction facing + real movement in open ground east of the village.
	var origin := Vector3(36.0, game.world.get_walkable_height(36.0, 22.0), 22.0)
	var directions: Array[Vector3] = [
		Vector3(0, 0, 1), Vector3(1, 0, 1).normalized(), Vector3(1, 0, 0),
		Vector3(1, 0, -1).normalized(), Vector3(0, 0, -1), Vector3(-1, 0, -1).normalized(),
		Vector3(-1, 0, 0), Vector3(-1, 0, 1).normalized(),
	]
	game.player.mouse_aim_enabled = false
	for dir in directions:
		game.player.reset_motion()
		game.player.global_position = origin
		game.player.face_aim(dir)
		game.player.move_input = Vector2(dir.x, dir.z)
		# Step synchronously so game._process cannot overwrite move_input.
		for _i in range(30):
			game.player._physics_process(DT)
		if game.player.facing.dot(dir) < 0.99:
			errors.append("Wrong facing for %s: %s" % [str(dir), str(game.player.facing)])
		var travelled: Vector3 = game.player.global_position - origin
		travelled.y = 0.0
		if travelled.length() < 0.8 or travelled.normalized().dot(dir) < 0.85:
			errors.append("Player did not travel toward %s (moved %s)" % [str(dir), str(travelled)])
	game.player.move_input = Vector2.ZERO
	game.player.reset_motion()

	for sprite_name in ["herb", "hide", "meat", "ore", "material", "fang"]:
		if not ResourceLoader.exists("res://assets/world_pickups/%s.png" % sprite_name):
			errors.append("World pickup sprite missing: " + sprite_name)
	_finish(errors)

func _finish(errors: Array[String]) -> void:
	if errors.is_empty():
		print("PASS 3D runtime smoke: world, HUD, 8-direction facing/movement, pickups")
	else:
		for problem in errors:
			push_error(problem)
	quit(0 if errors.is_empty() else 1)
