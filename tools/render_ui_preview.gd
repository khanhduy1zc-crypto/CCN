extends SceneTree

# Renders real HUD states (minimap/hotbar/toast, inventory modal, NPC dialog)
# at 1280x720 for docs/UI_Rest_* previews. Run under a virtual display:
#   xvfb-run -a $GODOT_BIN --path . --script res://tools/render_ui_preview.gd -- <prefix>
# Output: docs/<prefix>_hud.png, docs/<prefix>_inventory.png, docs/<prefix>_dialog.png

const SAVE_PATH: String = "user://co_trung_v021.json"

var _save_existed: bool = false
var _save_contents: String = ""
var _prefix: String = "UI_Rest_After"

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_prefix = args[0]
	call_deferred("_run")

func _backup_save() -> void:
	_save_existed = FileAccess.file_exists(SAVE_PATH)
	if _save_existed:
		var old: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
		if old != null:
			_save_contents = old.get_as_text()
			old.close()

func _restore_save() -> void:
	if _save_existed:
		var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if file != null:
			file.store_string(_save_contents)
			file.close()
	elif FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

func _capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png("res://docs/%s_%s.png" % [_prefix, name])
	print("captured ", name, " ", image.get_size())

func _run() -> void:
	_backup_save()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	seed(20261225)
	var packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var game: Node = packed.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.qa_mobility_session = true
	game._open_area("dam_nguyet_quang", "start", true)
	await process_frame
	await process_frame
	# Fake a running cooldown on slot 4 so the shade + seconds show.
	var gu_id: String = str(game.save_data.inventory.loadout[4])
	if gu_id != "":
		game.save_data.inventory.cooldown_until[gu_id] = game.elapsed + 6.0
	game.hud.show_area("Đầm Nguyệt Quang · Rừng Trúc")
	game.hud.show_message("Nhận được Nguyệt Quang Cổ · bấm K mở Túi Cổ")
	await process_frame
	await process_frame
	await _capture("hud")
	game.hud.show_inventory()
	await process_frame
	await process_frame
	await _capture("inventory")
	game.hud.show_dialog("A Lam", ["Đầm này trăng không bao giờ tắt hẳn. Cổ sư qua đây, nhớ đừng động vào nguyệt thạch khi sương xuống.", "Muốn qua cầu đá thì đi chậm thôi, rêu trơn lắm."], [{"label": "Hỏi về nguyệt thạch", "id": "ask"}, {"label": "Mua linh thảo", "id": "buy"}], {"role": "Người giữ đầm", "special": "a_lam"})
	await process_frame
	await process_frame
	await _capture("dialog")
	_restore_save()
	quit(0)
