extends SceneTree

# Exercise the real scene without reading or overwriting a player's save.
const FlightSave = preload("res://tests/flight_save_fixture.gd")

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _check_absorption() -> void:
	var save := SaveData021.new()
	save.cultivation.awaken()
	var initial: float = save.cultivation.essence
	var stones: int = save.inventory.count("nguyen_thach")
	_check(save.cultivation.start_absorption(save.inventory), "Could not start absorption")
	save.cultivation.tick(1.0)
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(save.snapshot()))
	var loaded := SaveData021.new()
	loaded.cultivation.restore(snapshot["cultivation"])
	loaded.inventory.restore(snapshot["inventory"])
	_check(loaded.cultivation.absorbing and is_equal_approx(loaded.cultivation.absorb_timer, save.cultivation.absorb_timer), "Reload interrupted stone absorption")
	loaded.cultivation.tick(2.0)
	_check(not loaded.cultivation.absorbing and is_equal_approx(loaded.cultivation.essence, initial + 14.0), "Absorption did not finish after reload")
	_check(loaded.inventory.count("nguyen_thach") == stones - 1, "Resuming absorption charged another stone")

func _visible_loot(game: Node) -> Array[String]:
	var ids: Array[String] = []
	for item in game.active_pickups:
		if is_instance_valid(item) and not item.is_queued_for_deletion() and game.save_data.pending_loot.has(item.pickup_id):
			ids.append(item.pickup_id)
	ids.sort()
	return ids

func _check_map_pause(game: Node) -> void:
	var essence: float = game.save_data.cultivation.essence
	var start: Vector3 = game.player.global_position
	var shot := Projectile3D.new()
	game.actors_root.add_child(shot)
	shot.configure(game, start + Vector3.UP, Vector3.RIGHT)
	var origin := shot.global_position
	game.melee_cooldown = 0.4
	game.hud.toggle_world_map()
	game.use_gu(5)
	await physics_frame
	await process_frame
	await physics_frame
	_check(game.mobility.mode == "wings" and game.player.global_position.is_equal_approx(start), "Map did not suspend flight")
	_check(is_equal_approx(game.save_data.cultivation.essence, essence), "Flight upkeep continued behind map")
	_check(is_equal_approx(game.melee_cooldown, 0.4), "Melee cooldown continued behind map")
	_check(shot.global_position.is_equal_approx(origin), "Projectile moved behind map")
	game.hud.toggle_world_map()
	await physics_frame
	await process_frame
	await physics_frame
	_check(game.save_data.cultivation.essence < essence, "Flight upkeep failed to resume")
	_check(game.melee_cooldown < 0.4, "Melee cooldown failed to resume")
	_check(shot.global_position.x > origin.x, "Projectile failed to resume")
	shot.queue_free()
	game.melee_cooldown = 0.0

func _check_enemy_pause(game: Node) -> void:
	for enemy in game.active_enemies:
		if enemy.spec.kind != "wolf" or enemy.is_boss():
			continue
		game.player.global_position = enemy.global_position + Vector3.RIGHT * 1.65
		enemy.state = "windup"
		enemy.telegraph = 0.001
		var hp: int = game.save_data.hp
		game.toggle_nurturing()
		var progress: float = game.save_data.cultivation.progress
		for panel in ["inventory", "map", "dialog", "settings", "aperture"]:
			match panel:
				"inventory": game.hud.show_inventory()
				"settings": game.hud.show_settings()
				"aperture": game.hud.show_aperture()
				"map": game.hud.toggle_world_map()
				"dialog": game.hud.show_dialog("Test", ["Test"], [])
			game.perform_action("kick")
			await physics_frame
			await process_frame
			await physics_frame
			_check(game.save_data.cultivation.progress == progress, "Cultivation advanced near wolf behind " + panel)
			_check(game.melee_cooldown == 0.0, "Attacked behind " + panel)
			_check(game.save_data.hp == hp and enemy.state == "windup", "Enemy continued attacking behind " + panel)
			game.hud.close_modal()
		game.toggle_nurturing()
		await physics_frame
		await physics_frame
		_check(game.save_data.hp < hp, "Enemy attack did not resume after closing menus")
		return
	_check(false, "Missing normal wolf for pause test")

func _check_respawn(game: Node) -> void:
	game.save_data.inventory.cooldown_until.clear()
	game.use_gu(5)
	_check(game.mobility.active(), "Could not take flight before defeat")
	game.player._horizontal_vel = Vector3.RIGHT * 12.0
	game.damage_player(250, "both")
	_check(not game.mobility.active() and game.player._horizontal_vel.is_zero_approx(), "Respawn retained flight or velocity")
	_check(game.player.global_position == game.world.spawn_point() and game.save_data.area_id == "co_nguyet_trai", "Respawn position or zone incorrect")
	_check(game.save_data.hp == game.save_data.max_hp, "Respawn did not restore health")

func _check_combat(game: Node) -> void:
	var wolf = null
	for enemy in game.active_enemies:
		if enemy.spec.id == "boss_cuong_lang_vuong":
			wolf = enemy
			break
	_check(wolf != null, "Missing wolf boss")
	if wolf == null:
		return
	game.player.global_position = wolf.global_position - Vector3.RIGHT * 1.5
	game.player.facing = Vector3.RIGHT
	var hp: float = wolf.hp
	game.apply_stun(0.5)
	game.perform_action("punch")
	_check(wolf.hp == hp and game.melee_cooldown == 0.0, "Punch bypassed stun")
	game.stun_timer = 0.0
	game.perform_action("kick")
	_check(wolf.hp == hp, "Kick applied damage before contact")
	for i in 12:
		await physics_frame
	_check(is_equal_approx(wolf.hp, hp - 11.0), "Kick failed to hit a nearby enemy exactly once")
	hp = wolf.hp
	game.perform_action("punch")
	_check(wolf.hp == hp and game.player.active_action == "kick", "Punch bypassed kick cooldown")

	# A kill just north of the zone boundary must still credit the wolf quest.
	var stones: int = game.save_data.inventory.count("nguyen_thach")
	wolf.global_position.z = -30.5
	wolf.take_hit(wolf.hp)
	var qp: Dictionary = game.save_data.quest_progress
	_check(qp.get("boss_duoi_chan_nui", false) and not qp.get("boss_nui_thanh_mao", false), "Wolf kill credited the wrong chapter")
	_check(game.save_data.inventory.count("nguyen_thach") == stones + 10, "Missing wolf reward")
	game._on_enemy_defeated(wolf.spec.id, wolf.global_position)
	_check(game.save_data.inventory.count("nguyen_thach") == stones + 10, "Duplicate wolf reward")

func _run() -> void:
	_check_absorption()
	var game: Node = load("res://scenes/Main.tscn").instantiate()
	game.save_data = FlightSave.new()
	game.qa_mobility_session = true
	root.add_child(game)
	var pos: Vector3 = game.player.global_position
	_check(game.mobility.mode == "wings" and game.world.is_water_at(pos.x, pos.z), "Airborne reload moved player away from river")
	_check(game.save_data.quest_progress.get("boss_ngoai_trai", false), "Old boss kill did not recover quest progress")
	await _check_map_pause(game)
	game.use_gu(5)
	_check(not game.mobility.active() and game.world.is_walkable_world(game.player.global_position), "Dismount stranded player in river")
	await _check_enemy_pause(game)
	game.player.global_position = game.world.spawn_point()
	game.hud.show_aperture()
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_R
	game._unhandled_key_input(key)
	_check(not game.save_data.cultivation.absorbing, "Keyboard triggered absorption behind a modal")
	game.toggle_nurturing()
	await process_frame
	await process_frame
	_check(game.save_data.cultivation.progress > 0.0, "Safe cultivation paused inside aperture")
	game.hud.close_modal()
	game._process(0.05)
	_check(game.save_data.cultivation.nurturing, "Closing cultivation panel cancelled nurturing")
	await _check_combat(game)
	var outside := _visible_loot(game)
	_check(outside.size() == 3, "Expected exactly one set of boss drops")
	game.apply_dialog_choice("enter_hoa_tuu")
	_check(_visible_loot(game).is_empty(), "Overworld loot appeared inside cavern")
	game.apply_dialog_choice("claim_hoa_tuu")
	_check(not game.save_data.quest_progress.get("hoa_tuu_claimed", false), "Claimed inheritance before defeating guardian")
	game._on_enemy_defeated("boss_hoa_tuu_khoi_loi", game.player.global_position)
	_check(_visible_loot(game).size() == 3, "Missing cavern loot")
	game.apply_dialog_choice("claim_hoa_tuu")
	var inventory: GuInventory021 = game.save_data.inventory
	_check(inventory.owned_gu.has("tuu_trung") and not inventory.equip("tuu_trung", 5, game.gu_system.database), "Passive Gu should be owned but cannot replace an active skill")
	_check(inventory.loadout[5] == "canh_duc", "Rejected equip removed wings")
	var stones: int = inventory.count("nguyen_thach")
	game.apply_dialog_choice("claim_hoa_tuu")
	_check(inventory.count("nguyen_thach") == stones, "Duplicate inheritance reward")
	game.apply_dialog_choice("exit_hoa_tuu")
	_check(_visible_loot(game) == outside, "Cavern exit should restore only overworld loot")
	_check_respawn(game)
	game.queue_free()
	await process_frame
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS gameplay_regressions_runtime: pause, flight, cultivation, combat, boss rewards, loot and respawn")
	quit(0 if failures.is_empty() else 1)
