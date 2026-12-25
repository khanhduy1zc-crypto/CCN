extends SceneTree

# Real runtime screenshots proving facing matches movement: runs Main.tscn
# in a real viewport (Xvfb), drives the player with WASD key events in all
# 8 directions and saves the unmodified viewport image per direction,
# plus bone-wing flight heading E and W.
# Run: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
#   --resolution 1280x720 --script res://tools/capture_direction_screenshots.gd

const OUT_DIR: String = "res://docs/runtime_screenshots"
const KEYS: Dictionary = {
	"S": [KEY_S], "SE": [KEY_S, KEY_D], "E": [KEY_D],
	"NE": [KEY_W, KEY_D], "N": [KEY_W], "NW": [KEY_W, KEY_A],
	"W": [KEY_A], "SW": [KEY_S, KEY_A],
}

func _initialize() -> void:
	call_deferred("_run")

func _key(keycode: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _capture(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var err: Error = image.save_png(OUT_DIR + "/" + file_name)
	print("CAPTURE ", file_name, " ", image.get_size(), " err=", err)

func _drive(game: Node, dir_name: String, frames: int) -> void:
	for key in KEYS[dir_name]:
		_key(key, true)
	for i in range(frames):
		await physics_frame
	print("DIR ", dir_name, " anim=", game.player.sprite.animation,
		" pos=", game.player.position)
	await _capture("direction_%s.png" % dir_name.to_lower())
	for key in KEYS[dir_name]:
		_key(key, false)
	await physics_frame

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var game: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	for i in range(90):
		await process_frame
	game._open_area("dam_nguyet_quang", "from_west", true)
	for i in range(30):
		await process_frame
	var start: Vector2 = game.area.tile_world(Vector2i(42, 32))
	for dir_name in ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]:
		game.player.position = start
		game.player.move_velocity = Vector2.ZERO
		await _drive(game, dir_name, 40)
	# Bone wings: grant/equip like the VFX capture tool, activate, fly E/W.
	var skills: Array[String] = ["nguyet_quang", "hoa_tien", "cuong_luc", "ngoc_bi", "thao_moc", "anh_bo", "trinh_sat", "kiem_don", "canh_duc"]
	for i in range(skills.size()):
		game.save_data.inventory.obtain_gu(skills[i])
		game.save_data.inventory.cooldown_until.erase(skills[i])
		game.save_data.inventory.equip(skills[i], i, game.gu_system.database)
	game.qa_mobility_session = true
	if not game.save_data.cultivation.awakened:
		game.save_data.cultivation.awaken()
	game.save_data.cultivation.rank = 2
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	game.player.position = start
	game.use_gu(8)
	for i in range(30):
		await physics_frame
	for dir_name in ["E", "W"]:
		game.player.position = start
		game.player.move_velocity = Vector2.ZERO
		for key in KEYS[dir_name]:
			_key(key, true)
		for i in range(35):
			await physics_frame
		print("WINGS ", dir_name, " anim=", game.player.sprite.animation,
			" rig=", game.player.mobility_visual.visual.animation)
		await _capture("direction_wings_%s.png" % dir_name.to_lower())
		for key in KEYS[dir_name]:
			_key(key, false)
		await physics_frame
	print("DONE direction screenshots")
	quit(0)
