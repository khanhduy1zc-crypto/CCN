extends SceneTree
## Integrated old-base upgrade runtime screenshots (env props/atmosphere +
## VFX glow/rings together, real frames at 1280x720, not composites).
## Run windowed under Xvfb with an isolated HOME so no real save is read:
##   HOME=/tmp/ccn-oldbase-home xvfb-run -a -s "-screen 0 1280x720x24" \
##     godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##     --script res://tests/old_upgrade_capture.gd

var game: Node
var failures: int = 0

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
	if err != OK or img.get_size() != Vector2i(1280, 720):
		failures += 1

func _goto(map_id: String, cell: Vector2i) -> void:
	game._open_area(map_id, "start", true)
	await process_frame
	var props: Array = game.area.map_data.get("objects", {}).get("props", [])
	print("AREA ", map_id, " props=", props.size(), " pickups=", game.active_pickups.size())
	if props.is_empty():
		push_error("No env props built for " + map_id)
		failures += 1
	game.player.position = game.area.tile_world(cell)
	game.camera.position = game.player.position

func _run() -> void:
	var scene: PackedScene = load("res://scenes/Main.tscn")
	game = scene.instantiate()
	root.add_child(game)
	await _wait(1.2)
	game.qa_mobility_session = true

	# Gu loadout for the cast/flight shots (RAM only, QA session).
	if not game.save_data.cultivation.awakened:
		game.save_data.cultivation.awaken()
	game.save_data.cultivation.rank = 2
	game.save_data.cultivation.stage = 0
	var loadout: Array[String] = ["nguyet_quang", "thao_moc", "canh_duc"]
	for i in range(loadout.size()):
		game.save_data.inventory.obtain_gu(loadout[i])
		game.save_data.inventory.cooldown_until.erase(loadout[i])
		game.save_data.inventory.equip(loadout[i], i, game.gu_system.database)

	# 1. Son trai (Co Nguyet Trai): env props + warm atmosphere.
	await _goto("co_nguyet_trai", Vector2i(38, 44))
	_aim(Vector2(0.7, 0.7))
	await _wait(0.8)
	await _shot("old_upgrade_co_nguyet_trai.png")

	# 2. Ngoai Trai: real Nguyet Quang cast (additive glow + ground ring)
	#    over the bamboo-stream biome detail and props.
	await _goto("ngoai_trai", Vector2i(20, 30))
	_aim(Vector2(1.0, -0.25))
	await _wait(0.6)
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	game.use_gu(0)
	await _wait(0.22)
	await _shot("old_upgrade_ngoai_trai_nguyet_quang.png")
	await _wait(0.8)

	# 3. Canh Duc wing flight: airborne shadow ring + altitude guide.
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	_aim(Vector2(0.0, 1.0))
	await _wait(0.15)
	game.use_gu(2)
	await _wait(0.85)
	game.player.move_velocity = Vector2(200.0, 0.0)
	await _wait(0.25)
	print("WINGS mode=", game.mobility.mode, " altitude=", game.mobility.altitude)
	await _shot("old_upgrade_canh_duc_flight.png")
	game.player.move_velocity = Vector2.ZERO
	game.use_gu(2)
	await _wait(0.3)

	# 4. Cho duoi chan nui: market stalls/crates + warm dust atmosphere.
	await _goto("duoi_chan_nui", Vector2i(36, 41))
	_aim(Vector2(0.7, 0.7))
	await _wait(0.8)
	await _shot("old_upgrade_duoi_chan_nui.png")

	# 5. Nui Thanh Mao: cliff/bones props + cold mist atmosphere.
	await _goto("nui_thanh_mao", Vector2i(70, 39))
	_aim(Vector2(0.7, 0.7))
	await _wait(0.8)
	await _shot("old_upgrade_nui_thanh_mao.png")

	print("DONE old_upgrade captures failures=", failures)
	quit(0 if failures == 0 else 1)
