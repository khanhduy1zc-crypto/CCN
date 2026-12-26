extends SceneTree

const Arts := preload("res://modules/advanced_gu_3d.gd")
var path := "user://gu-ascension-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var game: Node
var errors: Array[String] = []
var origin: Vector3

func _initialize() -> void:
	_run.call_deferred()

func _open() -> void:
	game = load("res://scenes/Main.tscn").instantiate()
	game.save_data.save_path = path
	root.add_child(game)
	game.hud.touch_mode = true
	for enemy in game.active_enemies:
		enemy.set_physics_process(false)

func _check(ok: bool, message: String) -> void:
	if not ok:
		errors.append(message)

func _advance() -> void:
	var cult: Cultivation021 = game.save_data.cultivation
	cult.stage = 3
	cult.progress = 100.0
	cult.essence = cult.max_essence()
	game.try_breakthrough()

func _target(distance: float) -> Enemy3D:
	var enemy := Enemy3D.new()
	enemy.initialize({"kind":"wolf", "world_pos":origin + Vector3.RIGHT * distance, "hp":100}, game.world, game)
	game.actors_root.add_child(enemy)
	game.active_enemies.append(enemy)
	enemy.set_physics_process(false)
	return enemy

func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	for i in 10:
		for kind in ["moon_impact", "fire_impact", "blood_bloom", "flight_land"]:
			var fx := GuVfx3D.spawn(stage, Vector3(i, 0, 0), kind)
			_check(not fx._pieces.is_empty(), "Light budget hid a skill")
	_check(get_node_count_in_group(&"gu_flash") == 4, "Unbounded simultaneous flashes")
	for kind in ["khai_khieu", "cultivation_aura", "song_nguyet_cast"]:
		var fx := GuVfx3D.spawn(stage, Vector3.ZERO, kind, Vector3.FORWARD, true, -0.9)
		_check(fx != null and not fx._pieces.is_empty(), "Missing Gu ceremony effect " + kind)
	_check(get_node_count_in_group(&"gu_flash") <= 4, "Ceremony broke the light budget")
	var trails := 0
	for i in 60:
		if GuVfx3D.spawn(stage, Vector3(i, 0, 0), "flight_trail", Vector3.FORWARD) != null:
			trails += 1
	_check(trails == 0, "Trails spawned past the live cap")
	for i in 80:
		await process_frame
	_check(stage.get_child_count() == 0 and get_node_count_in_group(&"gu_flash") == 0 and get_node_count_in_group(&"gu_vfx") == 0, "Effect or flash leaked")
	stage.queue_free()
	_open()
	game.apply_dialog_choice("awaken")
	game.hud.close_modal()
	var save: SaveData021 = game.save_data
	var bag := save.inventory
	game._award_boss_progress("boss_cuong_lang_vuong", "duoi_chan_nui", game.player.position)
	_check(not bag.owned_gu.has("song_nguyet"), "Wolf alone bypassed rank II")
	_advance()
	_check(bag.loadout[3] == "thao_moc" and bag.loadout.has("song_nguyet"), "Breakthrough displaced a skill or missed twin moons")
	game._award_boss_progress("boss_bach_thu_vuong", "nui_thanh_mao", game.player.position)
	_check(bag.loadout.has("doc_cham"), "No needle from summit")
	save.quest_progress.boss_bi_dong_hoa_tuu = true
	game.apply_dialog_choice("claim_hoa_tuu")
	_check(not bag.owned_gu.has("huyet_khi"), "Inheritance bypassed rank III")
	_advance()
	_check(bag.loadout.has("huyet_khi"), "Rank III reward missing")
	_check(Arts.unlock(save, game.gu_system.database).is_empty(), "Duplicate rewards")
	var old := SaveData021.new()
	old.quest_progress = save.quest_progress.duplicate()
	old.cultivation.rank = 3
	old.inventory.loadout.fill("nguyet_quang")
	Arts.unlock(old, game.gu_system.database)
	_check(old.inventory.owned_gu.size() == 3 and old.inventory.loadout.count("nguyet_quang") == 10, "Full loadout lost during upgrade")
	origin = Vector3(36, game.world.get_walkable_height(36, 22), 22)
	game.player.position = origin
	game.player.face_aim(Vector3.RIGHT)
	var first := _target(2.0)
	var second := _target(4.0)
	var third := _target(6.0)
	var last := _target(8.0)
	await physics_frame
	await physics_frame
	save.cultivation.essence = 0.0
	game.use_gu(bag.loadout.find("doc_cham"))
	_check(first.hp == 100 and not bag.cooldown_until.has("doc_cham"), "Failed cast spent cooldown")
	save.cultivation.essence = 60.0
	game.use_gu(bag.loadout.find("doc_cham"))
	game.use_gu(bag.loadout.find("doc_cham"))
	_check([first.hp,second.hp,third.hp,last.hp] == [65.0,77.0,88.0,100.0], "Piercing damage or target cap")
	_check(save.cultivation.essence == 49.0, "Needle cost or cooldown")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	wall.add_child(shape)
	game.actors_root.add_child(wall)
	wall.position = origin + Vector3(1.0, 0.85, 0)
	await physics_frame
	Arts.needle(game, origin + Vector3.UP * 0.85, Vector3.RIGHT)
	_check(first.hp == 65, "Needle pierced wall")
	wall.queue_free()
	await physics_frame
	game.use_gu(bag.loadout.find("song_nguyet"))
	for i in 12:
		await physics_frame
	_check(first.hp == 31 and second.hp == 77, "Twin moons did not land twice at close range")
	save.hp = 70
	game.use_gu(bag.loadout.find("huyet_khi"))
	game.player.face_aim(Vector3.LEFT)
	game.perform_melee_combo()
	for i in 22:
		await physics_frame
	_check(save.hp == 70, "Miss restored health")
	first.hp = 1
	first.defeated.connect(game._on_enemy_defeated)
	game.player.face_aim(Vector3.RIGHT)
	game.perform_melee_combo()
	for i in 12:
		await physics_frame
	Arts.siphon(game)
	_check(save.hp == 73 and first.hp < 31 and game.gu_system.has_buff("blood_gap"), "Siphon or gap failed")
	var autosave := SaveData021.new()
	autosave.save_path = path
	_check(autosave.load_game() and autosave.hp == 73, "Killing blow missed healing in autosave")
	game.queue_free()
	await process_frame
	await process_frame
	_open()
	_check(game.gu_system.has_buff("blood") and game.save_data.inventory.cooldown_until.has("doc_cham"), "Reload lost buff or cooldown")
	_check(game.save_data.inventory.owned_gu.count("huyet_khi") == 1, "Reload duplicated Gu")
	game.gu_system.tick(5.1, game.save_data, game.elapsed)
	var hp_before: int = game.save_data.hp
	Arts.siphon(game)
	_check(game.save_data.hp == hp_before, "Expired buff healed player")
	game.start_mobility_qa()
	_check(game.save_data.cultivation.rank == 3 and game.save_data.inventory.owned_gu.has("doc_cham"), "F8 missing advanced Gu")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(path)
	for message in errors:
		push_error(message)
	if errors.is_empty():
		print("PASS advanced Gu progression, full slots, rays, cooldown, twin hit, siphon, reload")
	quit(0 if errors.is_empty() else 1)
