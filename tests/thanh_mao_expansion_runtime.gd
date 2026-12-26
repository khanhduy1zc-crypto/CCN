extends SceneTree

const StoryQuestsScript = preload("res://modules/story_quests.gd")

# Thanh Mao Son expansion: pond terrace, bamboo grove, rock cave, ruined
# dais, signposts, two NPCs and five collectible resources must exist and
# stay reachable without disturbing terrain heights or save data.
func _initialize() -> void:
	call_deferred("_run_checks")

func _run_checks() -> void:
	var errors: Array[String] = []
	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	if main_scene == null:
		push_error("Main.tscn missing")
		quit(1)
		return
	var game: Node = main_scene.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	var world: Node = game.world
	if world == null:
		errors.append("World missing")
		_finish(errors)
		return

	# 1. Expansion scenery nodes exist under the mountain holder.
	for node_name in ["ThanhMaoExpansion", "DamNguyetQuang", "TrucLamThanhMao", "HangDaNguyetQuang", "DaiDaCoThanhMao", "ThanhMaoMilestone"]:
		if world.find_child(node_name, true, false) == null:
			errors.append("Missing expansion node: " + node_name)
	var signposts: int = _count_named(world, "ThanhMaoSignpost")
	if signposts < 4:
		errors.append("Expected >=4 Thanh Mao signposts, got %d" % signposts)

	# 2. New NPCs are spawned with lore dialog wired through story quests.
	var npc_ids: Array[String] = []
	for raw in world.npcs_meta:
		npc_ids.append(str(raw.get("id", "")))
	for npc_id in ["tm_patrol", "tm_herb_girl"]:
		if not npc_ids.has(npc_id):
			errors.append("Missing NPC meta: " + npc_id)
	for special in ["thanh_mao_patrol", "moon_pond"]:
		var dlg: Dictionary = StoryQuestsScript.npc_dialog(special, {"name": "Kiểm tra"}, game.save_data)
		if (dlg.get("lines", []) as Array).size() < 2:
			errors.append("Dialog too short for special: " + special)
		if (dlg.get("options", []) as Array).is_empty():
			errors.append("Dialog has no options for special: " + special)

	# 3. New resources use existing pickup kinds and sit on walkable ground.
	var found: Dictionary = {}
	for raw in world.resources_meta:
		found[str(raw.get("id", ""))] = raw
	for res_id in ["res_tm_herb_pond", "res_tm_herb_grove", "res_tm_ore_cave", "res_tm_clue_shrine", "res_tm_herb_pond_north"]:
		if not found.has(res_id):
			errors.append("Missing resource meta: " + res_id)
			continue
		var pos: Vector3 = found[res_id].get("pos", Vector3.ZERO)
		if not world.is_walkable_world(pos):
			errors.append("Resource not on walkable ground: " + res_id)
		if absf(pos.y - world.get_walkable_height(pos.x, pos.z)) > 0.01:
			errors.append("Resource height mismatch: " + res_id)

	# 4. Pond basin blocks entry, cave mouth and dais approach stay open.
	var pond_center := Vector3(4.0, world.get_terrain_height(4.0, -45.0) + 0.4, -45.0)
	if not _point_blocked(pond_center):
		errors.append("Moon pond basin has no blocking collider")
	var cave_mouth := Vector3(14.2, world.get_terrain_height(14.2, -55.6) + 0.9, -55.6)
	if _point_blocked(cave_mouth):
		errors.append("Rock cave mouth is blocked; ore vein unreachable")

	# 5. Trail itself remains walkable past the new dressing.
	for z in [-34.0, -40.0, -46.0, -52.0, -58.0]:
		var tx: float = world.get_mountain_trail_x(z)
		if not world.is_walkable_world(Vector3(tx, 0.0, z)):
			errors.append("Mountain trail blocked at z=%s" % str(z))

	_finish(errors)

func _count_named(node: Node, needle: String) -> int:
	var total: int = 1 if node.name.contains(needle) else 0
	for child in node.get_children():
		total += _count_named(child, needle)
	return total

func _point_blocked(at: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	var query := PhysicsPointQueryParameters3D.new()
	query.position = at
	query.collision_mask = 1
	return not space.intersect_point(query, 4).is_empty()

func _finish(errors: Array[String]) -> void:
	if errors.is_empty():
		print("THANH_MAO_EXPANSION_RUNTIME PASS")
		quit(0)
	else:
		for err in errors:
			push_error(err)
		print("THANH_MAO_EXPANSION_RUNTIME FAIL (%d)" % errors.size())
		quit(1)
