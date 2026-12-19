extends SceneTree

# Chapter 2, fixed 60 Hz. Start on the road at Ngoai Trai and use actual combat inputs.
const KING := "boss_thiet_bi_tru_vuong"
var path := "user://boar-hunt-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var failures: Array[String] = []
var game: Node
var boss: Boar3D

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures.append(reason)
		push_error(reason)

func _open() -> void:
	game = load("res://scenes/Main.tscn").instantiate()
	game.save_data.save_path = path
	root.add_child(game)
	game.hud.touch_mode = true
	boss = null
	for enemy in game.active_enemies:
		if enemy.spec.id == KING:
			boss = enemy

func _approach() -> void:
	var p: Vector3 = boss.anchor + Vector3.BACK * 7.0
	p.y = game.world.get_walkable_height(p.x, p.z)
	game.player.reset_motion()
	game.player.position = p
	game._snap_camera_to_player()

func _wait_for(phase: String, frames: int) -> bool:
	for i in frames:
		await physics_frame
		if boss.state == phase:
			return true
	_check(false, "Expected %s, got %s" % [phase, boss.state])
	return false

func _run() -> void:
	seed(491)
	_open()
	game.apply_dialog_choice("awaken")
	game.hud.close_modal()
	var stones: int = game.save_data.inventory.count("nguyen_thach")
	_approach()
	for i in 23:
		await physics_frame
	_check(boss.lane_locked and boss._charge_lane.is_visible_in_tree(), "No locked lane")
	game.player.face_aim(boss.position - game.player.position)
	game.use_gu(1)
	await _wait_for("stomp", 95)
	_check(boss.hp == boss.max_hp - 21, "Early Moonlight should damage without interrupting charge")
	_check(not boss.stomp_broken, "Early Moonlight interrupted stomp")
	for i in 17:
		await physics_frame
	_check(boss.position.distance_to(boss.anchor) > 7.5, "Charge cancelled on acceleration")
	_check(game.save_data.hp == 87, "Standing in the lane should take exactly one hit")
	_check(boss._telegraph_ring.visible and not boss._charge_lane.visible, "Wrong stomp telegraph")
	# A miss during the warning spends essence and must not cancel impact.
	game.player.face_aim(Vector3.FORWARD)
	game.use_gu(1)
	await physics_frame
	_check("Ra khỏi" in game.hud.boss_cue.text, "Cooldown should offer escape")
	await _wait_for("recover", 70)
	_check(game.save_data.hp == 77 and not boss.stomp_broken, "Miss prevented delayed stomp")
	_check(boss.hp == boss.max_hp - 21, "Shot away from the boss hit it")
	_check(game.save_data.inventory.cooldown_until.get("nguyet_quang", 0.0) > game.elapsed, "Miss did not consume cooldown")
	game.save_data.hp = 1
	await _wait_for("charge", 180)
	for i in 44:
		await physics_frame
		if game.save_data.hp == 100:
			break
	_check(game.player.position.distance_to(game.world.spawn_point("start")) < 1.0, "Lethal charge did not respawn player")
	await physics_frame
	_check(not boss._telegraph_root.visible and boss.state == "rest", "Attack survived defeat")
	_check(not game.save_data.quest_progress.has("boss_ngoai_trai"), "Defeat awarded victory")
	game.queue_free()
	await process_frame
	await process_frame
	_open()
	_check(game.save_data.hp == 100 and is_instance_valid(boss), "Retry save did not restore hunt")
	_approach()
	await _fight()
	_check(game.save_data.quest_progress.get("boss_ngoai_trai", false), "Victory missing")
	_check(game.save_data.inventory.count("nguyen_thach") == stones + 8, "Quest stones not awarded once")
	_check("+8" in game.hud.toast.text, "Reward notice missing")
	await process_frame
	await process_frame
	_check("Chương 3" in game.hud.quest_label.text and not game.hud.boss_cue.visible, "Victory did not advance HUD")
	game.queue_free()
	await process_frame
	await process_frame
	_open()
	_check(boss == null and game.save_data.pending_loot.size() == 3, "Reload lost loot or respawned boss")
	_check(game.save_data.inventory.count("nguyen_thach") == stones + 8, "Reload duplicated reward")
	for drop in game.active_pickups:
		if KING in drop.pickup_id and drop.item_id == "nguyen_thach":
			game.player.position = drop.position
			game.perform_action("interact")
			break
	var restored := SaveData021.new()
	restored.save_path = path
	_check(restored.load_game() and restored.inventory.count("nguyen_thach") == stones + 20 and restored.pending_loot.size() == 2, "Picking up 12 more stones did not persist")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(path)
	if failures.is_empty():
		print("PASS boar hunt: charge, missed shot, stomp, defeat/retry, interrupt, melee, victory and reload")
	quit(0 if failures.is_empty() else 1)

func _fight() -> void:
	var player: Player3D = game.player
	var fired := false
	var interrupts := 0
	var combo := false
	for _frame in 1400:
		await physics_frame
		if boss.state == "dead":
			break
		var offset := boss.position - player.position
		var toward := Vector2(offset.x, offset.z)
		if boss.state == "alert":
			fired = false
			if boss.lane_locked:
				var side := Vector2(boss.charge_direction.z, -boss.charge_direction.x)
				if -toward.dot(side) < 2.9:
					player.move_input = side
		elif boss.state == "stomp" and not fired and boss.warning_time < 0.82:
			_check("[1]" in game.hud.boss_cue.text, "Ready Moonlight slot missing")
			player.face_aim(offset)
			game.use_gu(1)
			fired = true
		elif boss.state == "recover" and boss.stomp_broken:
			if fired:
				interrupts += 1
				_check(boss.recovery_time > 2.3 and not boss._telegraph_root.visible, "No opening after interrupt")
				fired = false
			if toward.length() > 2.0:
				player.move_input = toward.normalized()
			if toward.length() < 2.6:
				player.face_aim(offset)
				game.perform_melee_combo()
				if player.active_action == "kick":
					combo = true
	_check(interrupts > 0 and combo, "No successful counter combo")
	_check(game.save_data.hp == 100, "Sidestep and interruption failed to avoid damage")
