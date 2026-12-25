extends SceneTree

# Real runtime screenshots for actors v2: runs scenes/Main.tscn in a real
# viewport (Xvfb), drives movement through the touch joystick (facing follows
# travel), activates sword/wings through the real use_gu path, and saves the
# unmodified viewport image. No compositing or annotation.
# Run: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
#   --resolution 1280x720 --script res://tools/capture_actors_v2_screenshots.gd

const OUT_DIR: String = "res://docs/runtime_screenshots"

func _initialize() -> void:
	call_deferred("_run")

func _wait_frames(count: int) -> void:
	for i in range(count):
		await process_frame

func _drive(game: Node, dir: Vector2, frames: int) -> void:
	for i in range(frames):
		game.hud.joystick.vector = dir
		await physics_frame

func _capture(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var path: String = OUT_DIR + "/" + file_name
	var err: Error = image.save_png(path)
	print("CAPTURE ", path, " ", image.get_size(), " err=", err)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	var game: Node = main_scene.instantiate()
	root.add_child(game)
	await _wait_frames(90)
	game.hud.touch_mode = true
	# Scene 1: hero beside the first NPCs of the starting area.
	if not game.active_npcs.is_empty():
		game.player.position = game.active_npcs[0].position + Vector2(-70, 46)
		await _wait_frames(30)
	await _capture("actors_v2_01_village.png")
	# Scene 2: walking east in open ground; face must point along travel.
	game._open_area("dam_nguyet_quang", "from_west", true)
	await _wait_frames(30)
	game.player.position = game.area.tile_world(Vector2i(30, 40))
	await _wait_frames(20)
	await _drive(game, Vector2(1, 0), 40)
	print("WALK anim=", game.player.sprite.animation)
	await _capture("actors_v2_02_walk_east.png")
	game.hud.joystick.vector = Vector2.ZERO
	await _wait_frames(20)
	# Grant/equip mobility Gu like the VFX capture does.
	var all_skills: Array[String] = ["nguyet_quang", "hoa_tien", "cuong_luc", "ngoc_bi", "thao_moc", "anh_bo", "trinh_sat", "kiem_don", "canh_duc"]
	for i in range(all_skills.size()):
		game.save_data.inventory.obtain_gu(all_skills[i])
		game.save_data.inventory.cooldown_until.erase(all_skills[i])
		game.save_data.inventory.equip(all_skills[i], i, game.gu_system.database)
	game.qa_mobility_session = true
	if not game.save_data.cultivation.awakened:
		game.save_data.cultivation.awaken()
	game.save_data.cultivation.rank = 2
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	# Scene 3: bone wings, flying south-east (flap + root at shoulder blades).
	game.player.position = game.area.tile_world(Vector2i(42, 32))
	await _wait_frames(20)
	game.use_gu(8)
	await _wait_frames(30)
	await _drive(game, Vector2(1, 1).normalized(), 10)
	print("WINGS anim=", game.player.sprite.animation,
		" rig=", game.player.mobility_visual.visual.animation)
	await _capture("actors_v2_03_wings_southeast.png")
	game.hud.joystick.vector = Vector2.ZERO
	await _wait_frames(20)
	# Scene 4: flying sword, moving east.
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	game.mobility.end("qa_switch", game.area, game.player.position)
	await _wait_frames(30)
	game.player.position = game.area.tile_world(Vector2i(42, 32))
	await _wait_frames(20)
	game.use_gu(7)
	await _wait_frames(30)
	if game.mobility.mode != "sword":
		game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
		game.use_gu(7)
		await _wait_frames(30)
	print("SWORD mode=", game.mobility.mode)
	await _drive(game, Vector2(1, 0), 10)
	print("SWORD anim=", game.player.sprite.animation,
		" rig=", game.player.mobility_visual.visual.animation)
	await _capture("actors_v2_04_sword_east.png")
	print("DONE actors v2 screenshots")
	quit(0)
