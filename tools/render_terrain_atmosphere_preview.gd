extends SceneTree

# Real runtime screenshots (1280x720, HUD on) for the terrain/atmosphere
# re-bake. Run under a virtual display (rendering must be live):
#   xvfb-run -a $GODOT_BIN --path . --script res://tools/render_terrain_atmosphere_preview.gd
# Output dir from env TERRAIN_SHOT_DIR (default docs/), file prefix from
# TERRAIN_SHOT_PREFIX (default "Terrain_Atmosphere_Runtime").

const SAVE_PATH: String = "user://co_trung_v021.json"

var _save_existed: bool = false
var _save_contents: String = ""

func _initialize() -> void:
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

func _capture(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png(path)
	print("saved ", path, " ", image.get_size())

func _run() -> void:
	_backup_save()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	seed(20261225)
	var out_dir: String = OS.get_environment("TERRAIN_SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://docs")
	var prefix: String = OS.get_environment("TERRAIN_SHOT_PREFIX")
	if prefix == "":
		prefix = "Terrain_Atmosphere_Runtime"
	var packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var game: Node = packed.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.qa_mobility_session = true
	# Village: houses, stone road and grass in one frame.
	game._open_area("co_nguyet_trai", "start", true)
	await process_frame
	await process_frame
	game.player.position = game.area.tile_world(Vector2i(36, 38))
	game.camera.position = game.player.position + Vector2(0, -40)
	for i in range(30):
		await process_frame
	await _capture(out_dir.path_join(prefix + "_CoNguyetTrai.png"))
	# Pond: water depth, shore foam, bamboo and fog/motes.
	game._open_area("dam_nguyet_quang", "start", true)
	await process_frame
	await process_frame
	game.player.position = game.area.tile_world(Vector2i(40, 32))
	game.camera.position = game.player.position + Vector2(0, -40)
	for i in range(30):
		await process_frame
	await _capture(out_dir.path_join(prefix + "_DamNguyetQuang.png"))
	_restore_save()
	quit()
