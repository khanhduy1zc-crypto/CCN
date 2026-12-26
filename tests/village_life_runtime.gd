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
		for cluster in ["HerbStall", "GuFoodStall", "TeaCorner", "WaterJars", "KhaiKhieuQueue", "CoupletScrolls", "AcademyDrum", "ShrineIncense", "VillageWell", "ChoppingBlock", "VillageDog", "VillageCat", "AcademyBirds"]:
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
		var desks := 0
		var planters := 0
		for cluster_node in village_life.get_children():
			if cluster_node.name.contains("StudyDesk"):
				desks += 1
			if cluster_node.name.contains("MoonOrchidPlanter"):
				planters += 1
		if desks < 3 or planters < 2:
			errors.append("Study desks/moon orchids missing: %d/%d" % [desks, planters])
		if village_life.get_child_count() < 34:
			errors.append("Village life looks sparse: %d clusters" % village_life.get_child_count())

	var ambient_ids: Array[String] = ["student_a", "student_b", "herb_vendor", "herb_customer", "gufood_vendor", "tea_guest", "village_child", "chicken_granny", "academy_scribe", "water_carrier"]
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

	# Daily-life activities: hands busy, props attached, lines to say.
	var expected_activity: Dictionary = {
		"elder": "lecture", "student_a": "read", "academy_scribe": "write",
		"chicken_granny": "sweep", "villager_4": "pound", "villager_3": "hammer",
		"water_carrier": "carry", "village_child": "play", "guard": "drill",
		"herb_vendor": "vend", "tea_guest": "sip", "villager_1": "cultivate",
	}
	for npc_id in expected_activity:
		if not found.has(npc_id):
			errors.append("Activity NPC missing: " + npc_id)
			continue
		var npc: Node = found[npc_id]
		if npc.current_activity() != str(expected_activity[npc_id]):
			errors.append("%s activity is %s, want %s" % [npc_id, npc.current_activity(), expected_activity[npc_id]])
		if npc._ambient_lines().size() < 3:
			errors.append(npc_id + " has too few ambient lines")
	for prop_id in ["student_a", "chicken_granny", "water_carrier", "village_child", "academy_scribe"]:
		if found.has(prop_id) and found[prop_id]._activity_prop == null:
			errors.append(prop_id + " has no activity prop")

	# After Khai Khiếu the village greets its new Cổ sư.
	if found.has("student_a"):
		var before: int = found["student_a"]._ambient_lines().size()
		game.save_data.quest_progress["khai_khieu"] = true
		var after_lines: Array = found["student_a"]._ambient_lines()
		if after_lines.size() != before + 1:
			errors.append("Post-Khai-Khiếu greeting line missing")
		game.save_data.quest_progress.erase("khai_khieu")

	# Id-specific conversations carry academy/market lore, not the fallback.
	var story_quests: GDScript = load("res://modules/story_quests.gd")
	for npc_id in ["student_a", "academy_scribe", "gufood_vendor", "water_carrier"]:
		var dlg: Dictionary = story_quests.npc_dialog("", {"id": npc_id, "name": "Tộc nhân"}, game.save_data)
		var dlg_lines: Array = dlg.get("lines", [])
		if dlg_lines.size() < 3 or str(dlg_lines[0]).contains("chắp tay hành lễ"):
			errors.append(npc_id + " dialog fell back to generic lines")

	if errors.is_empty():
		print("PASS village life: desks/queue/well/animals, zero colliders, NPC activities + lore talk")
	else:
		for problem in errors:
			push_error(problem)
	quit(0 if errors.is_empty() else 1)
