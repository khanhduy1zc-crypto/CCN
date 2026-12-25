extends SceneTree

# Renders the real Gu skill VFX in the real Dam Nguyet Quang area so the
# preview shows depth against terrain/actor, not flat icons on a dark card.
# Run under a virtual display (rendering must be live, not headless):
#   xvfb-run -a $GODOT_BIN --path . --script res://tools/render_vfx_preview_stage4.gd
# Frames land in /tmp/vfx_frames/<skill>_<frame>.png; the Python composer
# tools/make_vfx_preview_stage4.py turns them into the contact sheet + GIF.

const GuSkillFxScript: GDScript = preload("res://world/gu_skill_fx.gd")
const SAVE_PATH: String = "user://co_trung_v021.json"
const OUT_DIR: String = "/tmp/vfx_frames"
const SKILLS: Array = [
	["nguyet_quang", "moon_muzzle", Vector2(30, -32)],
	["hoa_tien", "fire_muzzle", Vector2(30, -32)],
	["cuong_luc", "strength_burst", Vector2(0, -24)],
	["ngoc_bi", "jade_activate", Vector2(0, -24)],
	["thao_moc", "heal_bloom", Vector2(0, 0)],
	["anh_bo", "speed_burst", Vector2(0, -24)],
	["trinh_sat", "scout_pulse", Vector2(0, 0)],
	["kiem_don", "sword_launch", Vector2(0, -24)],
	["canh_duc", "wing_launch", Vector2(0, -24)]
]
const FRAMES_PER_SKILL: int = 10
const FRAME_STEP: float = 0.04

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

func _run() -> void:
	_backup_save()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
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
	if game.hud != null:
		game.hud.visible = false
	# Scenic spot south of Nguyet Dinh, near A Lam and the pond edge.
	game.player.position = game.area.tile_world(Vector2i(40, 30))
	game.player.facing = Vector2.RIGHT
	game.camera.position = game.player.position + Vector2(0, -30)
	await process_frame
	await process_frame
	for entry in SKILLS:
		var skill_id: String = entry[0]
		var fx_kind: String = entry[1]
		var offset: Vector2 = entry[2]
		var fx: Node = GuSkillFxScript.spawn(game.actors_root, game.player.position + offset, fx_kind, Vector2.RIGHT)
		# Software rendering is slow, so drive the effect clock manually:
		# frame N always shows age N * FRAME_STEP regardless of real FPS.
		fx.set_process(false)
		for frame_i in range(FRAMES_PER_SKILL):
			fx.age = float(frame_i) * FRAME_STEP
			fx.queue_redraw()
			game.camera.position = game.player.position + Vector2(0, -30)
			await process_frame
			await _capture("%s/%s_%02d.png" % [OUT_DIR, skill_id, frame_i])
		fx.queue_free()
		await process_frame
		print("rendered ", skill_id)
	_restore_save()
	quit(0)
