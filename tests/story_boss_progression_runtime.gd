extends SceneTree

const SAVE_PATH: String = "user://co_trung_v021.json"
const StoryQuestsScript: GDScript = preload("res://modules/story_quests.gd")

var original_save_existed: bool = false
var original_save_contents: String = ""

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, reason: String) -> bool:
	if not condition:
		push_error("story_boss_progression FAIL: " + reason)
	return condition

func _backup_save() -> void:
	original_save_existed = FileAccess.file_exists(SAVE_PATH)
	if original_save_existed:
		var old: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
		if old != null:
			original_save_contents = old.get_as_text()
			old.close()

func _restore_save() -> void:
	if original_save_existed:
		var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if file != null:
			file.store_string(original_save_contents)
			file.close()
	elif FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

func _find_boss_by_title(main: Node, expected_title: String):
	for enemy in main.active_enemies:
		if is_instance_valid(enemy) and enemy.is_boss() and enemy.display_title() == expected_title:
			return enemy
	return null

func _run() -> void:
	_backup_save()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	var failures: int = 0
	var packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	if not _check(packed != null, "Main.tscn failed to load"):
		_restore_save()
		quit(1)
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	# Keep test mutations isolated from user's disk save.
	main.qa_mobility_session = true
	var hud: TouchHud021 = main.hud
	if not _check(hud != null and hud.quest_label != null, "HUD quest_label missing"):
		failures += 1

	# 1) StoryQuestsScript.current_objective advances across all 6 chapters -> completed.
	var mock_save: SaveData021 = SaveData021.new()
	var c1: Dictionary = StoryQuestsScript.current_objective(mock_save)
	if not _check(StoryQuestsScript.map_target_id(mock_save, true) == "exit_cavern", "Wrong cavern marker at c1"):
		failures += 1
	if not _check(StoryQuestsScript.map_target_id(mock_save, false) == "academy", "Wrong overworld marker at c1"):
		failures += 1
	if not _check(str(c1.get("chapter", "")).begins_with("Chương 1") and not bool(c1.get("completed", true)), "Chapter 1 mismatch"):
		failures += 1
	mock_save.quest_progress["khai_khieu"] = true
	var c2: Dictionary = StoryQuestsScript.current_objective(mock_save)
	if not _check(StoryQuestsScript.map_target_id(mock_save, false) == "boss_thiet_bi_tru_vuong", "Wrong overworld marker at c2"):
		failures += 1
	if not _check(str(c2.get("chapter", "")).begins_with("Chương 2") and not bool(c2.get("completed", true)), "Chapter 2 mismatch"):
		failures += 1
	mock_save.quest_progress["boss_ngoai_trai"] = true
	var c3: Dictionary = StoryQuestsScript.current_objective(mock_save)
	if not _check(StoryQuestsScript.map_target_id(mock_save, false) == "boss_cuong_lang_vuong", "Wrong overworld marker at c3"):
		failures += 1
	if not _check(str(c3.get("chapter", "")).begins_with("Chương 3") and not bool(c3.get("completed", true)), "Chapter 3 mismatch"):
		failures += 1
	mock_save.quest_progress["boss_duoi_chan_nui"] = true
	mock_save.cultivation.rank = 1
	var c4: Dictionary = StoryQuestsScript.current_objective(mock_save)
	if not _check(StoryQuestsScript.map_target_id(mock_save, false) == "", "Wrong overworld marker at c4"):
		failures += 1
	if not _check(str(c4.get("chapter", "")).begins_with("Chương 4") and not bool(c4.get("completed", true)), "Chapter 4 mismatch"):
		failures += 1
	mock_save.cultivation.rank = 2
	var c5: Dictionary = StoryQuestsScript.current_objective(mock_save)
	if not _check(StoryQuestsScript.map_target_id(mock_save, false) == "boss_bach_thu_vuong", "Wrong overworld marker at c5"):
		failures += 1
	if not _check(str(c5.get("chapter", "")).begins_with("Chương 5") and not bool(c5.get("completed", true)), "Chapter 5 mismatch"):
		failures += 1
	mock_save.quest_progress["boss_nui_thanh_mao"] = true
	var c6: Dictionary = StoryQuestsScript.current_objective(mock_save)
	if not _check(StoryQuestsScript.map_target_id(mock_save, true) == "boss_hoa_tuu_khoi_loi", "Wrong cavern marker at c6"):
		failures += 1
	if not _check(StoryQuestsScript.map_target_id(mock_save, false) == "deep_cave", "Wrong overworld marker at c6"):
		failures += 1
	if not _check(str(c6.get("chapter", "")).begins_with("Chương 6") and not bool(c6.get("completed", true)), "Chapter 6 mismatch"):
		failures += 1
	mock_save.quest_progress["boss_bi_dong_hoa_tuu"] = true
	var altar: Dictionary = StoryQuestsScript.current_objective(mock_save)
	if not _check(StoryQuestsScript.map_target_id(mock_save, true) == "inheritance_altar", "Wrong cavern marker at altar"):
		failures += 1
	if not _check(StoryQuestsScript.map_target_id(mock_save, false) == "deep_cave", "Wrong overworld marker at altar"):
		failures += 1
	if not _check(not altar.get("completed", true) and "truyền thừa" in str(altar.get("goal", "")).to_lower(), "Chapter 6 should direct the player to the inheritance altar"):
		failures += 1
	mock_save.quest_progress["hoa_tuu_claimed"] = true
	var done: Dictionary = StoryQuestsScript.current_objective(mock_save)
	if not _check(StoryQuestsScript.map_target_id(mock_save, false) == "", "Wrong overworld marker at done"):
		failures += 1
	if not _check(bool(done.get("completed", false)), "Completed chapter mismatch"):
		failures += 1

	# 2) HUD quest_label reflects current objective and updates on progression.
	main.save_data.quest_progress.erase("khai_khieu")
	await process_frame
	if not _check("Chương 1" in hud.quest_label.text, "HUD quest_label did not show Chapter 1"):
		failures += 1
	main.save_data.quest_progress["khai_khieu"] = true
	await process_frame
	if not _check("Chương 2" in hud.quest_label.text, "HUD quest_label did not advance to Chapter 2"):
		failures += 1

	# 3) Map bosses spawn and HUD boss_label reflects display_title().
	var boss_checks: Array = [
		["ngoai_trai", "Thiết Bì Trư Vương"],
		["duoi_chan_nui", "Cuồng Lang Vương"],
		["nui_thanh_mao", "Bách Thú Vương"]
	]
	for pair in boss_checks:
		var map_id: String = str(pair[0])
		var title: String = str(pair[1])
		var boss = _find_boss_by_title(main, title)
		if not _check(boss != null, "Boss missing in %s: %s" % [map_id, title]):
			failures += 1
			continue
		main.player.global_position = boss.global_position + Vector3(4.0, 0.0, 0.0)
		await process_frame
		if not _check(main.get_active_boss() == boss, "get_active_boss failed in %s" % map_id):
			failures += 1
		if not _check(title.to_upper() in hud.boss_label.text, "HUD boss_label missing %s (got '%s')" % [title.to_upper(), hud.boss_label.text]):
			failures += 1

	# 4) Defeating a map boss updates quest progress and grants rewards.
	var cuong_lang = _find_boss_by_title(main, "Cuồng Lang Vương")
	var cuong_lang_pos: Vector3 = cuong_lang.global_position if cuong_lang != null else Vector3(-68.0, 1.35, -12.0)
	var stones_before: int = main.save_data.inventory.count("nguyen_thach")
	main._on_enemy_defeated("boss_cuong_lang_vuong", cuong_lang_pos)
	if not _check(bool(main.save_data.quest_progress.get("boss_duoi_chan_nui", false)), "Boss defeat did not update quest_progress"):
		failures += 1
	if not _check(main.save_data.inventory.count("nguyen_thach") == stones_before + 10, "Boss defeat did not grant 10 stones"):
		failures += 1
	if not _check(main.save_data.inventory.owned_gu.has("thao_moc"), "Boss defeat did not grant thao_moc"):
		failures += 1

	# 5) NPC & building dialogs return non-empty lines.
	for special in ["herbalist", "guard", "hunter", "cave"]:
		var npc_d: Dictionary = StoryQuestsScript.npc_dialog(special, {"name": "Test NPC"}, main.save_data)
		var lines: Array = npc_d.get("lines", [])
		if not _check(lines.size() > 0, "npc_dialog empty for " + special):
			failures += 1
	for b_kind in ["academy", "shrine", "craft", "tea", "watch", "deep_cave"]:
		var b_d: Dictionary = StoryQuestsScript.building_dialog(b_kind, {"id": b_kind, "label": "Test"}, main.save_data)
		var b_lines: Array = b_d.get("lines", [])
		if not _check(b_lines.size() > 0, "building_dialog empty for " + b_kind):
			failures += 1

	# 6) New dialog choices: outpost_rest, shrine_meditate, refine_stones.
	main.save_data.hp = 50
	main.save_data.max_hp = 100
	main.apply_dialog_choice("outpost_rest")
	if not _check(main.save_data.hp == 80, "outpost_rest did not heal +30 HP"):
		failures += 1
	main.apply_dialog_choice("outpost_heal")
	if not _check(main.save_data.hp == 100, "outpost_heal did not cap HP at max_hp"):
		failures += 1
	main.save_data.cultivation.awaken()
	main.save_data.cultivation.essence = 5.0
	main.save_data.inventory.items["nguyen_thach"] = 3
	main.apply_dialog_choice("shrine_meditate")
	if not _check(main.save_data.inventory.count("nguyen_thach") == 2 and is_equal_approx(main.save_data.cultivation.essence, main.save_data.cultivation.max_essence()), "shrine_meditate failed"):
		failures += 1
	main.save_data.inventory.items["co_lieu"] = 2
	main.save_data.inventory.items["linh_thao"] = 1
	main.save_data.inventory.items["nguyen_thach"] = 0
	main.apply_dialog_choice("refine_stones")
	if not _check(main.save_data.inventory.count("co_lieu") == 0 and main.save_data.inventory.count("linh_thao") == 0 and main.save_data.inventory.count("nguyen_thach") == 4, "refine_stones failed"):
		failures += 1

	_restore_save()
	main.queue_free()
	await process_frame
	if failures == 0:
		print("PASS story_boss_progression_runtime: 6 chapters, 3 map bosses, HUD tracker, NPCs/buildings, choices")
	quit(0 if failures == 0 else 1)
