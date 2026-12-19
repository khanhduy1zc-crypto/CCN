extends SceneTree

const SAVE_PATH: String = "user://co_trung_v021.json"
const RigBuilderScript: GDScript = preload("res://actors3d/rig_builder_3d.gd")
const HoaTuuCavernScript: GDScript = preload("res://world3d/hoa_tuu_cavern_3d.gd")
const StoryQuestsScript: GDScript = preload("res://modules/story_quests.gd")

var original_save_existed: bool = false
var original_save_contents: String = ""

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, reason: String) -> bool:
	if not condition:
		push_error("chapter6_map_models FAIL: " + reason)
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

func _run() -> void:
	_backup_save()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	var failures: int = 0

	# 1) RigBuilder3D role props + beast variants
	var hero_rig: Dictionary = RigBuilderScript.build_humanoid_rig({
		"is_hero": true,
		"robe": Color(0.16, 0.24, 0.36),
		"trim": Color(0.75, 0.62, 0.35),
	})
	if not _check(hero_rig.has("visual_root") and hero_rig.has("wing_mount"), "Hero rig missing visual_root or wing_mount"):
		failures += 1
	hero_rig["visual_root"].free()

	for role in ["elder", "herbalist", "guard", "hunter", "merchant", "scholar", "cave", "villager"]:
		var npc_rig: Dictionary = RigBuilderScript.build_humanoid_rig({
			"is_hero": false,
			"prop_role": role,
			"robe": Color(0.25, 0.28, 0.32),
		})
		if not _check(npc_rig.has("visual_root") and npc_rig["visual_root"].get_child_count() > 0, "NPC rig failed for role " + role):
			failures += 1
		npc_rig["visual_root"].free()

	var wolf_king_rig: Dictionary = RigBuilderScript.build_wolf_rig("wolf_king", 1.3)
	var boar_boss_rig: Dictionary = RigBuilderScript.build_boar_rig(true, 1.3)
	if not _check(wolf_king_rig.has("visual_root") and boar_boss_rig.has("visual_root"), "Boss beast rigs failed"):
		failures += 1
	wolf_king_rig["visual_root"].free()
	boar_boss_rig["visual_root"].free()

	# 2) HoaTuuCavern3D analytical checks
	var cavern = HoaTuuCavernScript.new()
	root.add_child(cavern)
	await process_frame
	var spawn: Vector3 = cavern.spawn_point("start")
	if not _check(cavern.is_walkable_world(spawn, "ground"), "HoaTuuCavern3D spawn_point not walkable"):
		failures += 1
	var has_exit := false
	var has_altar := false
	for b in cavern.buildings_meta:
		var bid: String = str(b.get("id", ""))
		if bid == "exit_cavern":
			has_exit = true
		elif bid == "inheritance_altar":
			has_altar = true
	if not _check(has_exit and has_altar, "HoaTuuCavern3D missing exit_cavern or inheritance_altar"):
		failures += 1
	var has_ch6_boss := false
	for e in cavern.enemy_spawns_meta:
		if str(e.get("id", "")) == "boss_hoa_tuu_khoi_loi":
			has_ch6_boss = true
			break
	if not _check(has_ch6_boss, "HoaTuuCavern3D missing boss_hoa_tuu_khoi_loi"):
		failures += 1
	cavern.queue_free()
	await process_frame

	# 3) Full Main.tscn World Map + Chapter 6 Cavern Integration
	var packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	if not _check(packed != null, "Main.tscn failed to load"):
		_restore_save()
		quit(1)
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main.qa_mobility_session = true

	if not _check(main.hud != null and main.hud.world_map != null, "HUD world_map missing"):
		failures += 1
	else:
		main.hud.toggle_world_map()
		if not _check(main.hud.is_world_map_open(), "toggle_world_map() did not open map"):
			failures += 1
		main.hud.toggle_world_map()
		if not _check(not main.hud.is_world_map_open(), "toggle_world_map() did not close map"):
			failures += 1

	# Enter Hoa Tuu Cavern
	main.apply_dialog_choice("enter_hoa_tuu")
	await process_frame
	if not _check(main.world != null and main.world.map_id == "bi_dong_hoa_tuu", "enter_hoa_tuu did not switch to bi_dong_hoa_tuu"):
		failures += 1
	var found_cavern_boss := false
	for enemy in main.active_enemies:
		if is_instance_valid(enemy) and str(enemy.spec.get("id", "")) == "boss_hoa_tuu_khoi_loi":
			found_cavern_boss = true
			break
	if not _check(found_cavern_boss, "boss_hoa_tuu_khoi_loi not spawned in cavern"):
		failures += 1

	# Advance Chapters 1-5 flags so Chapter 6 objective is active, then defeat boss & claim inheritance
	main.save_data.quest_progress["khai_khieu"] = true
	main.save_data.quest_progress["boss_ngoai_trai"] = true
	main.save_data.quest_progress["boss_duoi_chan_nui"] = true
	main.save_data.cultivation.awakened = true
	main.save_data.cultivation.rank = 2
	main.save_data.quest_progress["boss_nui_thanh_mao"] = true
	var obj_ch6: Dictionary = StoryQuestsScript.current_objective(main.save_data)
	if not _check("Chương 6" in str(obj_ch6.get("chapter", "")), "Expected Chương 6 objective, got " + str(obj_ch6)):
		failures += 1

	main._on_enemy_defeated("boss_hoa_tuu_khoi_loi", main.player.global_position)
	if not _check(bool(main.save_data.quest_progress.get("boss_bi_dong_hoa_tuu", false)), "boss_bi_dong_hoa_tuu flag not set"):
		failures += 1

	var stones_before: int = main.save_data.inventory.count("nguyen_thach")
	main.apply_dialog_choice("claim_hoa_tuu")
	if not _check(bool(main.save_data.quest_progress.get("hoa_tuu_claimed", false)), "hoa_tuu_claimed flag not set"):
		failures += 1
	if not _check(main.save_data.inventory.count("nguyen_thach") == stones_before + 15, "claim_hoa_tuu did not grant +15 nguyen_thach"):
		failures += 1

	main.apply_dialog_choice("exit_hoa_tuu")
	await process_frame
	if not _check(main.world != null and main.world.map_id != "bi_dong_hoa_tuu" and main.player.global_position.z < -70.0, "exit_hoa_tuu did not return near deep_cave"):
		failures += 1

	if not _check(is_instance_valid(main._impact_sound) and main._impact_sound.is_inside_tree(), "Lost combat audio after returning from cave"):
		return
	# 4) Regression: Gu keys 0..9 + mobility fallback Vector2 + auto cave portal trigger
	main.start_mobility_qa()
	for s in range(0, 10):
		main.use_gu(s)
	await process_frame
	main.mobility.safe_ground = Vector2(999.0, 999.0)
	var end_res: Dictionary = main.mobility.end("test", main.world, Vector2(999.0, 999.0))
	if not _check(not bool(end_res.get("ended", false)) or end_res.get("landing") is Vector2, "mobility.end() landing must be Vector2"):
		failures += 1
	main._portal_prompt_cooldown = 0.0
	main.player.global_position = Vector3(0.0, main.world.get_walkable_height(0.0, -95.2), -95.2)
	main._check_cave_portal_entry(0.016)
	if not _check(main.dialog_open, "Stepping into Hang sau mouth should open cavern entry dialog"):
		failures += 1
	main.hud.close_modal()

	main.queue_free()
	await process_frame
	_restore_save()

	if failures > 0:
		print("CHAPTER 6 MAP & MODELS TEST FAILED: %d failure(s)" % failures)
		quit(1)
		return
	print("CHAPTER 6 MAP & MODELS TEST PASSED")
	quit(0)
