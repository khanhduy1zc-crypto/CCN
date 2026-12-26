extends SceneTree

# Living village checks: dressing exists, adds no colliders, ambient NPCs
# are present and their speech bubbles actually show near the player.
# godot --headless --fixed-fps 60 --path . --script res://tests/village_life_runtime.gd
func _initialize() -> void:
	call_deferred("_run_checks")

func _count_colliders(node: Node) -> int:
	var total := 0
	if node is CollisionObject3D:
		total += 1
	for child in node.get_children():
		total += _count_colliders(child)
	return total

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

	var village_life: Node = game.world.get_node_or_null("CoNguyetSonTrai/VillageLife")
	if village_life == null:
		errors.append("VillageLife dressing node missing")
	else:
		for cluster in ["HerbStall", "GuFoodStall", "TeaCorner", "WaterJars"]:
			if village_life.get_node_or_null(cluster) == null:
				errors.append("Village life cluster missing: " + cluster)
		var colliders := _count_colliders(village_life)
		if colliders != 0:
			errors.append("Village life must be visual-only, found %d colliders" % colliders)
		var banners := 0
		var lantern_strings := 0
		for cluster_node in village_life.get_children():
			if cluster_node.name.contains("BannerPole"):
				banners += 1
			if cluster_node.name.contains("LanternString"):
				lantern_strings += 1
		if banners < 2 or lantern_strings < 2:
			errors.append("Banners/lantern strings missing: %d/%d" % [banners, lantern_strings])
		if village_life.get_child_count() < 20:
			errors.append("Village life looks sparse: %d clusters" % village_life.get_child_count())

	var ambient_ids: Array[String] = ["student_a", "student_b", "herb_vendor", "herb_customer", "gufood_vendor", "tea_guest", "village_child", "chicken_granny"]
	var found: Dictionary = {}
	for npc in game.active_npcs:
		found[str(npc.npc_info.get("id", ""))] = npc
	for npc_id in ambient_ids:
		if not found.has(npc_id):
			errors.append("Ambient NPC missing: " + npc_id)

	# Speech bubble shows when its timer fires near the player, then hides.
	if found.has("herb_vendor"):
		var vendor: Node3D = found["herb_vendor"]
		game.player.global_position = vendor.global_position + Vector3(0.0, 0.0, 3.0)
		vendor._speech_timer = 0.01
		for _i in range(6):
			await physics_frame
		if vendor.speech_bubble == null or not vendor.speech_bubble.visible:
			errors.append("Vendor speech bubble did not show")
		elif vendor.speech_bubble.text == "":
			errors.append("Vendor speech bubble is empty")
		vendor._speech_timer = 0.01
		for _i in range(6):
			await physics_frame
		if vendor.speech_bubble.visible:
			errors.append("Vendor speech bubble did not hide")

	# The child is smaller and quicker than a normal villager.
	if found.has("village_child"):
		var child: Node3D = found["village_child"]
		if child.visual_root.scale.x > 0.85:
			errors.append("Village child is not child-sized")
		if child._walk_speed <= 2.2:
			errors.append("Village child does not run")

	if errors.is_empty():
		print("PASS village life: stalls/tea/jars, zero colliders, ambient NPCs talk")
	else:
		for problem in errors:
			push_error(problem)
	quit(0 if errors.is_empty() else 1)
