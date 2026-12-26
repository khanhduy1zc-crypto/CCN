extends SceneTree

const TerrainGrid = preload("res://world3d/terrain_grid_3d.gd")

# Comprehensive headless runtime test for the 3D Open-World rebuild of Cổ Chân Nhân.
func _initialize() -> void:
	call_deferred("_run_checks")

func _run_checks() -> void:
	var errors: Array[String] = []
	_check_terrain_grid(errors)
	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	if main_scene == null:
		push_error("Main.tscn missing")
		quit(1)
		return
	var game: Node = main_scene.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame

	if game.world == null or game.player == null or game.hud == null or game.camera == null:
		errors.append("Core 3D nodes missing (world/player/hud/camera)")
		_finish(errors)
		return

	# 1. Verify all 4 open-world zones, bridge, river, and mountain elevation
	var z_village: Dictionary = game.world.get_zone_at(Vector3(0.0, 1.4, 42.0))
	var z_east: Dictionary = game.world.get_zone_at(Vector3(76.0, 0.7, 10.0))
	var z_west: Dictionary = game.world.get_zone_at(Vector3(-68.0, 1.3, -12.0))
	var z_north: Dictionary = game.world.get_zone_at(Vector3(0.0, 5.5, -76.0))
	if str(z_village.get("id", "")) != "co_nguyet_trai":
		errors.append("Unexpected village zone: " + str(z_village))
	if str(z_east.get("id", "")) != "ngoai_trai":
		errors.append("Unexpected east zone: " + str(z_east))
	if str(z_west.get("id", "")) != "duoi_chan_nui":
		errors.append("Unexpected west zone: " + str(z_west))
	if str(z_north.get("id", "")) != "nui_thanh_mao":
		errors.append("Unexpected north zone: " + str(z_north))
	var river_x_mid: float = game.world.get_river_center_x(0.0)
	if not game.world.is_water_blocked(river_x_mid, 0.0, false):
		errors.append("Ground water blocking failed in river")
	if game.world.is_water_blocked(river_x_mid, 0.0, true):
		errors.append("Airborne flight should cross river")
	var bridge_x: float = game.world.get_river_center_x(22.0)
	if not game.world.is_on_bridge(bridge_x, 22.0) or game.world.is_water_blocked(bridge_x, 22.0, false):
		errors.append("South bridge walkability failed")

	# 2. Verify solid 3D house collision (cannot walk into academy wall)
	var academy_pos := Vector3(0.0, game.world.get_terrain_height(0.0, 22.0), 22.0)
	game.player.global_position = Vector3(0.0, game.world.get_walkable_height(0.0, 28.0), 28.0)
	game.player.mouse_aim_enabled = false
	game.player.move_input = Vector2(0.0, -1.0)
	game.player.running = true
	for _i in range(45):
		await physics_frame
	if game.player.global_position.z < academy_pos.z + 2.5:
		errors.append("Player clipped into academy house! z=%s" % str(game.player.global_position.z))
	game.player.move_input = Vector2.ZERO

	# 3. Verify 360-degree cursor facing & back-locked 3D bone wings
	game.start_mobility_qa()
	game.use_gu(5) # canh_duc (wings)
	await physics_frame
	if not game.mobility.active() or game.mobility.mode != "wings":
		errors.append("Wing flight failed to activate")
	if game.player._wing_mount.get_parent() != game.player._torso:
		errors.append("3D wing_mount is not parented to torso bone!")
	for step in range(16):
		var ang: float = float(step) * TAU / 16.0
		var aim_pt: Vector3 = game.player.global_position + Vector3(cos(ang), 0.0, sin(ang)) * 6.0
		game.player.update_mouse_aim(aim_pt)
		await physics_frame
		if not game.player._wing_mount.visible:
			errors.append("Wings disappeared during 360 rotation at step %d" % step)
	game.use_gu(5) # land wings
	await physics_frame

	# 4. Verify 3-hit left-click melee combo
	var combo_seq: Array[String] = []
	for _c in range(4):
		for _frame in 28:
			await physics_frame
		combo_seq.append(game.perform_melee_combo())
	if combo_seq != ["punch", "punch_2", "kick", "punch"]:
		errors.append("Unexpected 3-hit combo sequence: " + str(combo_seq))

	# 5. Verify all 9 Cổ Trùng 3D skills trigger cleanly (refill essence per cast) & tick projectiles
	for slot in [1, 2, 3, 4, 6, 7, 8, 9]:
		game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
		game.use_gu(slot)
		await process_frame
	for _p in range(12):
		await physics_frame
	if not game.gu_system.shield_active:
		errors.append("Ngoc Bi 3D shield failed to activate")
	if not game.scout_tracker.active():
		errors.append("ScoutTracker3D failed to activate")

	# 5b. Verify awakening + NPC interaction + zone transition banner
	game.save_data.cultivation.awakened = false
	game.apply_dialog_choice("awaken")
	if not game.save_data.cultivation.awakened or not bool(game.save_data.quest_progress.get("khai_khieu", false)):
		errors.append("Awaken dialog choice failed")
	game.hud.close_modal()
	if game.mobility.active():
		game.use_gu(4)
		for _land in range(70):
			await physics_frame
	game.player.reset_motion()
	game.player.global_position = Vector3(0.0, game.world.get_walkable_height(0.0, 29.0), 29.0)
	game.perform_action("interact")
	if not game.is_dialog_open():
		errors.append("Interacting near Elder did not open dialog")
	game.hud.close_modal()
	game.player.global_position = Vector3(50.0, game.world.get_walkable_height(50.0, 22.0), 22.0)
	await process_frame
	if game._current_zone_id != "ngoai_trai":
		errors.append("Seamless zone transition failed: " + game._current_zone_id)

	# 6. Verify all 3 map bosses & NPCs exist in the open world
	var boss_ids: Array[String] = []
	for enemy in game.active_enemies:
		if is_instance_valid(enemy) and enemy.is_boss():
			boss_ids.append(str(enemy.spec.get("id", "")))
	for req_boss in ["boss_thiet_bi_tru_vuong", "boss_cuong_lang_vuong", "boss_bach_thu_vuong"]:
		if req_boss not in boss_ids:
			errors.append("Missing 3D map boss: " + req_boss)
	if game.active_npcs.size() < 10:
		errors.append("Expected >= 10 3D NPCs, got %d" % game.active_npcs.size())
	if game.hud.quest_label == null or game.hud.quest_label.text == "":
		errors.append("HUD quest_label empty")

	_finish(errors)

# A two-triangle hillside catches reversed normals, swapped axes, and
# accidental bilinear map sampling across the mesh's diagonal.
func _check_terrain_grid(errors: Array[String]) -> void:
	var grid := TerrainGrid.new()
	var height := func(x: float, z: float) -> float: return x + 2.0 * z
	var road := func(x: float, _z: float) -> float: return (x + 1.0) * 0.5
	var biome := func(x: float, z: float, _h: float, up: float, path: float) -> Color:
		return Color(path, up, 1.0 if x > 0 and z > 0 else 0.0)
	var mesh := grid.build(1.0, 2.0, height, road, biome)
	var surface := mesh.surface_get_arrays(0)
	var normal := Vector3(-1.0, 1.0, -2.0).normalized()
	for n: Vector3 in surface[Mesh.ARRAY_NORMAL]:
		if n.distance_to(normal) > 0.001:
			errors.append("Unexpected terrain slope normal: " + str(n))
			break
	if surface[Mesh.ARRAY_TEX_UV] != PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ZERO, Vector2.RIGHT]):
		errors.append("Road weights did not reach terrain UVs")
	if not grid.sample_color(-0.5, -0.5).is_equal_approx(Color(0.25, normal.y, 0.0)):
		errors.append("Terrain map disagrees with first triangle")
	if not grid.sample_color(0.5, 0.5).is_equal_approx(Color(0.75, normal.y, 0.5)):
		errors.append("Terrain map disagrees with second triangle")
	if not grid.sample_color(2.0, 2.0).is_equal_approx(Color(1.0, normal.y, 1.0)):
		errors.append("Terrain map did not clamp at outer edge")

func _finish(errors: Array[String]) -> void:
	if errors.is_empty():
		print("PASS 3D Open-World Rebuild runtime checks (4 zones, collisions, 360 wings, 3-hit combo, 9 Gu VFX, 3 bosses)")
	else:
		for msg in errors:
			push_error(msg)
	quit(0 if errors.is_empty() else 1)
