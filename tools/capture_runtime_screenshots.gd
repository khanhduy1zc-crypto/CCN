extends SceneTree

# Real runtime screenshots: runs scenes/Main.tscn in a real viewport (Xvfb),
# moves the player through actual areas, activates real Gu skills, and saves
# the unmodified viewport image. No compositing or annotation.
# Run: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
#   --resolution 1280x720 --script res://tools/capture_runtime_screenshots.gd

const OUT_DIR: String = "res://docs/runtime_screenshots"

func _initialize() -> void:
	call_deferred("_run")

func _wait_frames(count: int) -> void:
	for i in range(count):
		await process_frame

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
	# Scene 1: starting village with the new character-frame HUD.
	print("AREA ", game.area.map_id, " player=", game.player.position)
	await _capture("01_co_nguyet_trai_hud.png")
	# Scene 2: Dam Nguyet Quang pavilion / stone lamps.
	game._open_area("dam_nguyet_quang", "from_west", true)
	await _wait_frames(30)
	game.player.position = game.area.tile_world(Vector2i(42, 32))
	await _wait_frames(45)
	print("AREA ", game.area.map_id, " player=", game.player.position)
	await _capture("02_dam_nguyet_quang_nguyet_dinh.png")
	# Scene 3: real wolves/boar in the same area (teleport near a boar spawn,
	# enemies keep their own AI/animation).
	game.player.position = game.area.tile_world(Vector2i(61, 41))
	await _wait_frames(45)
	await _capture("03_dam_nguyet_quang_mobs.png")
	game.player.position = game.area.tile_world(Vector2i(52, 16))
	await _wait_frames(45)
	await _capture("03b_dam_nguyet_quang_wolf.png")
	# Scene 4: activate real Gu skills through the game's own use_gu path.
	game.player.position = game.area.tile_world(Vector2i(42, 32))
	await _wait_frames(30)
	# Grant/equip Gu the same way tests/gu_skills_vfx_runtime.gd does, so the
	# real use_gu path fires (fresh save has an empty loadout).
	var all_skills: Array[String] = ["nguyet_quang", "hoa_tien", "cuong_luc", "ngoc_bi", "thao_moc", "anh_bo", "trinh_sat", "kiem_don", "canh_duc"]
	for i in range(all_skills.size()):
		game.save_data.inventory.obtain_gu(all_skills[i])
		game.save_data.inventory.cooldown_until.erase(all_skills[i])
		game.save_data.inventory.equip(all_skills[i], i, game.gu_system.database)
	game.qa_mobility_session = true
	if not game.save_data.cultivation.awakened:
		game.save_data.cultivation.awaken()
	game.save_data.cultivation.rank = 2
	game.save_data.cultivation.stage = 0
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	game.save_data.inventory.add("nguyen_thach", 87)
	await _wait_frames(5)
	print("HUD essence='", game.hud.essence_text.text, "' pos=", game.hud.essence_text.position, " aptitude='", game.hud.aptitude_label.text, "' pos=", game.hud.aptitude_label.position)
	game.use_gu(0)
	await _wait_frames(4)
	await _capture("04_vfx_nguyet_quang.png")
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	game.use_gu(7)
	await _wait_frames(6)
	await _capture("05_vfx_kiem_don.png")
	print("DONE runtime screenshots")
	quit(0)
