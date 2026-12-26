extends SceneTree
## Baseline runtime screenshots of the old base before upgrades (real frames,
## not composites). Run under Xvfb with an isolated HOME so no real save is read:
##   HOME=/tmp/ccn-oldbase-capture-home xvfb-run -a -s "-screen 0 1280x720x24" \
##     godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##     --script res://tools/capture_old_base_before.gd

var game: Node

func _init() -> void:
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _aim(screen_dir: Vector2) -> void:
	root.warp_mouse(Vector2(640, 360) + screen_dir * 240.0)

func _shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var path: String = "res://docs/runtime_screenshots/" + file_name
	var err: int = img.save_png(path)
	print("CAPTURE ", path, " size=", img.get_size(), " err=", err)

func _run() -> void:
	var scene: PackedScene = load("res://scenes/Main.tscn")
	game = scene.instantiate()
	root.add_child(game)
	await _wait(1.2)
	print("START area=", game.area.map_id, " player=", game.player.position)

	# 1. Main village (Co Nguyet Son Trai), hero stepped south of the NPC crowd.
	game.player.position = game.area.tile_world(Vector2i(35, 47))
	game.camera.position = game.player.position
	_aim(Vector2(0.7, 0.7))
	await _wait(0.4)
	await _shot("old_base_before_village.png")

	# Prepare Gu loadout for the outdoor shots (RAM only, QA session).
	if not game.save_data.cultivation.awakened:
		game.save_data.cultivation.awaken()
	game.save_data.cultivation.rank = 2
	game.save_data.cultivation.stage = 0
	var loadout: Array[String] = ["nguyet_quang", "hoa_tien", "ngoc_bi", "thao_moc", "canh_duc"]
	for i in range(loadout.size()):
		game.save_data.inventory.obtain_gu(loadout[i])
		game.save_data.inventory.cooldown_until.erase(loadout[i])
		game.save_data.inventory.equip(loadout[i], i, game.gu_system.database)

	# 2. Outdoor area with monsters: Ngoai Trai, near wolf_0 (tile 24,27).
	game._open_area("ngoai_trai", "start", true)
	await _wait(0.5)
	game.player.position = game.area.tile_world(Vector2i(20, 30))
	game.camera.position = game.player.position
	_aim(Vector2(0.85, -0.35))
	await _wait(0.6)
	print("OUTDOOR area=", game.area.map_id, " enemies=", game.active_enemies.size(), " player=", game.player.position)
	await _shot("old_base_before_outdoor_enemies.png")

	# 3-5. Cast VFX: Nguyet Quang, Hoa Tien, Ngoc Bi + Thao Moc.
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	_aim(Vector2(1.0, -0.25))
	await _wait(0.15)
	game.use_gu(0)
	await _wait(0.22)
	await _shot("old_base_before_skill_nguyet_quang.png")
	await _wait(0.8)

	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	_aim(Vector2(1.0, 0.2))
	await _wait(0.15)
	game.use_gu(1)
	await _wait(0.22)
	await _shot("old_base_before_skill_hoa_tien.png")
	await _wait(0.9)

	game.save_data.hp = maxi(1, game.save_data.max_hp - 30)
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	_aim(Vector2(0.0, 1.0))
	await _wait(0.15)
	game.use_gu(2)
	await _wait(0.12)
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	game.use_gu(3)
	await _wait(0.18)
	await _shot("old_base_before_skill_ngoc_bi_thao_moc.png")
	await _wait(0.8)

	# 6. Wing flight (Canh Duc) outdoors.
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	_aim(Vector2(0.0, 1.0))
	await _wait(0.15)
	game.use_gu(4)
	await _wait(0.9)
	print("WINGS mode=", game.mobility.mode, " altitude=", game.mobility.altitude, " wing_front_visible=", game.player.wing_front.visible)
	await _shot("old_base_before_wings.png")
	print("DONE captures")
	quit(0)
