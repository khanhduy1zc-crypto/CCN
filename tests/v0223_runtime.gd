extends SceneTree
# Run with: godot --headless --path . --script res://tests/v0223_runtime.gd
# This is an actual Godot runtime test, NOT run by the packaging assistant.
# Preserves the previous save even if the test fails.

var original_save_existed: bool = false
var original_save_contents: String = ""
const SAVE_PATH: String = "user://co_trung_v021.json"

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, reason: String) -> bool:
	if not condition:
		push_error("v0.22.3 FAIL: " + reason)
	return condition

func _restore_save() -> void:
	if original_save_existed:
		var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if file != null:
			file.store_string(original_save_contents)
			file.close()
	elif FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

func _run() -> void:
	original_save_existed = FileAccess.file_exists(SAVE_PATH)
	if original_save_existed:
		var old: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
		if old != null:
			original_save_contents = old.get_as_text()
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
	var hud: Node = main.get("hud")
	if not _check(hud != null and is_instance_valid(hud), "HUD missing"):
		_restore_save()
		quit(1)
		return
	# 1) Modal dialogue width and real choice buttons.
	hud.show_dialog("Gia lão học đường", [
		"Đại điển Khai Khiếu bắt đầu. Hãy tập trung tinh thần và bước qua dòng sông ánh sáng.",
		"Đây là câu dài kiểm tra giao diện nhiều dòng: chữ tiếng Việt phải tự xuống dòng theo từ, không được ép mỗi dòng một ký tự."], [
		{"id":"awaken", "label":"Tham gia Khai Khiếu"}, {"id":"close", "label":"Để sau"}],
		{"id":"academy_elder", "role":"elder", "name":"Gia lão học đường"})
	await process_frame
	await process_frame
	if not _check(hud.dialog_text != null and hud.dialog_text.size.x >= 220.0, "Dialogue text collapsed to a narrow column"):
		failures += 1
	if not _check(hud.dialog_choices != null and hud.dialog_choices.get_child_count() >= 3, "Dialogue choices missing"):
		failures += 1
	if not _check(hud.dialog_portrait != null and hud.dialog_portrait.size.x <= 126.0, "Portrait occupies dialogue width"):
		failures += 1
	# 2) One-time awakening and save/load. Restore user save afterwards.
	main.save_data.cultivation.awakened = false
	main.save_data.cultivation.essence = 0.0
	main.save_data.cultivation.progress = 0.0
	main.save_data.quest_progress.erase("khai_khieu")
	hud._dialog_action("awaken")
	await process_frame
	var cult = main.save_data.cultivation
	if not _check(cult.awakened and is_equal_approx(cult.aptitude, 44.0) and cult.rank == 1 and cult.stage == 0, "Awakening state incorrect"):
		failures += 1
	if not _check(main.save_data.quest_progress.get("khai_khieu", false) == true, "Quest flag not saved"):
		failures += 1
	var before_essence: float = cult.essence
	var restored: SaveData021 = SaveData021.new()
	if not _check(restored.load_game() and restored.cultivation.awakened and restored.quest_progress.get("khai_khieu", false), "Save/load awakening failed"):
		failures += 1
	main.apply_dialog_choice("awaken")
	if not _check(is_equal_approx(cult.essence, before_essence), "Awakening repeated and reset essence"):
		failures += 1
	# 3) Actual world-model atlases attached to AnimatedSprite2D frames.
	var player_sprite: DirectionSprite021 = main.player.sprite
	var hero_frame: Texture2D = player_sprite.sprite_frames.get_frame_texture("idle_S", 0)
	if not _check(hero_frame is AtlasTexture and "assets/production/hero_idle_8dir.png" in (hero_frame as AtlasTexture).atlas.resource_path, "Hero is not using native production world sprite"):
		failures += 1
	for npc in main.active_npcs:
		var frame: Texture2D = npc.sprite.sprite_frames.get_frame_texture("idle_S", 0)
		if not _check(frame is AtlasTexture and "world_models/" in (frame as AtlasTexture).atlas.resource_path, "NPC still uses legacy on-map sprite"):
			failures += 1
			break
	_restore_save()
	main.queue_free()
	await process_frame
	if failures == 0:
		print("PASS v0.22.3: dialogue width, choices, portrait, awakening, persistence and world-sprite integration")
	quit(0 if failures == 0 else 1)
