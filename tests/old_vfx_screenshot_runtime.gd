extends SceneTree

# Temporary QA harness: real runtime casts at 1280x720, saves PNG evidence.
const GuSkillFxScript: GDScript = preload("res://world/gu_skill_fx.gd")

var game: Node

func _initialize() -> void:
	call_deferred("_run")

func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img: Image = root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("res://docs/runtime_screenshots")
	var err: int = img.save_png("res://docs/runtime_screenshots/old_vfx_" + name + ".png")
	print("SHOT ", name, " err=", err, " size=", img.get_size())

func _wait(sec: float) -> void:
	await create_timer(sec).timeout

func _cast(slot: int) -> void:
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	game.save_data.inventory.cooldown_until.clear()
	game.use_gu(slot)

func _run() -> void:
	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	game = main_scene.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	game.qa_mobility_session = true
	game._open_area("ngoai_trai", "start", true)
	await process_frame
	if not game.save_data.cultivation.awakened:
		game.save_data.cultivation.awaken()
	game.save_data.cultivation.rank = 2
	game.save_data.cultivation.stage = 0
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	var skills: Array[String] = ["nguyet_quang", "hoa_tien", "cuong_luc", "ngoc_bi", "thao_moc", "anh_bo", "trinh_sat", "kiem_don", "canh_duc"]
	for i in range(skills.size()):
		game.save_data.inventory.obtain_gu(skills[i])
		game.save_data.inventory.equip(skills[i], i, game.gu_system.database)
	game.player.face_aim(Vector2.RIGHT)
	await _wait(0.4)

	# 1. Nguyet Quang: muzzle glow + trail mid-flight, then impact burst.
	_cast(0)
	await _wait(0.10)
	await _shot("nguyet_quang_cast")
	GuSkillFxScript.spawn(game.actors_root, game.player.position + Vector2(150.0, -34.0), "moon_impact", Vector2.RIGHT)
	await _wait(0.09)
	await _shot("nguyet_quang_impact")
	await _wait(0.6)

	# 2. Hoa Tien: muzzle + trail, then impact burst.
	_cast(1)
	await _wait(0.10)
	await _shot("hoa_tien_cast")
	GuSkillFxScript.spawn(game.actors_root, game.player.position + Vector2(150.0, -34.0), "fire_impact", Vector2.RIGHT)
	await _wait(0.10)
	await _shot("hoa_tien_impact")
	await _wait(0.7)

	# 3. Thao Moc: bloom burst, then lingering leaf aura after burst fades.
	game.save_data.hp = maxi(1, game.save_data.max_hp - 30)
	_cast(4)
	await _wait(0.16)
	await _shot("thao_moc_bloom")
	await _wait(0.85)
	await _shot("thao_moc_aura")
	await _wait(1.8)

	# 4. Trinh Sat: opening pulse, then repeating scout waves.
	_cast(6)
	await _wait(0.22)
	await _shot("trinh_sat_pulse")
	await _wait(1.1)
	await _shot("trinh_sat_waves")

	game.scout_tracker.clear()
	game.gu_system.scout_timer = 0.0
	await _wait(0.3)

	# 5. Canh Duc wing flight: launch burst, then airborne shadow/altitude ring.
	_cast(8)
	await _wait(0.14)
	await _shot("canh_duc_launch")
	await _wait(0.7)
	game.player.move_velocity = Vector2(200.0, 0.0)
	await _wait(0.25)
	await _shot("canh_duc_flight")
	game.player.move_velocity = Vector2.ZERO
	_cast(8)
	await _wait(0.3)

	# 6. Kiem Don sword flight altitude ring (bonus).
	_cast(7)
	await _wait(0.8)
	await _shot("kiem_don_flight")
	_cast(7)
	await _wait(0.2)
	print("PASS old vfx screenshots")
	quit(0)
