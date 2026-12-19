extends SceneTree

# Run the scene at a fixed 60 Hz. Only the targets' AI is paused for placement.
var game: Node
var actor: Player3D
var start: Vector3
var errors: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		errors.append(message)

func _frames(count: int) -> void:
	for tick in count:
		await physics_frame

func _target(offset: Vector3, boss := false) -> Enemy3D:
	var enemy := Enemy3D.new()
	enemy.initialize({
		"id": "qa_%d" % game.active_enemies.size(), "hp": 100.0,
		"kind": "boss" if boss else "wolf", "world_pos": start + offset
	}, game.world, game)
	game.actors_root.add_child(enemy)
	game.active_enemies.append(enemy)
	enemy.set_physics_process(false)
	return enemy

func _aim() -> void:
	actor.reset_motion()
	actor.global_position = start
	actor.face_aim(Vector3.RIGHT)

func _impact() -> bool:
	for item in game.actors_root.get_children():
		if item is GuVfx3D and item.kind == "melee_contact" and not item.is_queued_for_deletion():
			return true
	return false

func _run() -> void:
	game = load("res://scenes/Main.tscn").instantiate()
	game.qa_mobility_session = true
	game.save_data.save_path = "user://combat-qa-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(game)
	await physics_frame
	game.start_mobility_qa()
	# Keep the headless viewport cursor from steering a buffered follow-up.
	game.hud.touch_mode = true
	actor = game.player
	start = actor.global_position
	for enemy in game.active_enemies:
		enemy.set_physics_process(false)
	game.active_enemies.clear()
	_aim()
	var first := _target(Vector3(1.55, 0, -0.45))
	var second := _target(Vector3(1.65, 0, 0.45))
	var behind := _target(Vector3.LEFT * 1.5)
	var far := _target(Vector3.RIGHT * 5.0)
	var escaping := _target(Vector3.RIGHT * 1.8)
	var scale_before := Engine.time_scale
	_check(game.perform_melee_combo() == "punch", "Jab was not accepted")
	_check(game.perform_melee_combo() == "", "Second punch ignored cooldown")
	await _frames(3)
	_check(first.hp == 100.0 and second.hp == 100.0 and not _impact(), "Early damage or impact")
	escaping.global_position = start + Vector3.RIGHT * 6.0
	actor.aim_facing = Vector3.LEFT
	for tick in 9:
		await physics_frame
		if first.hp < 100.0:
			break
	_check(first.hp == 93.0 and second.hp == 93.0 and _impact(), "Jab did not hit both targets on contact")
	_check(escaping.hp == 100.0 and behind.hp == 100.0 and far.hp == 100.0, "Out-of-range or rear hit")
	_check(actor.hitstop_timer > 0 and first.hitstop_timer > 0 and game._shake_timer > 0, "Missing local hitstop or camera shake")
	var jab_sound: AudioStream = game._impact_sound.stream
	_check(jab_sound != null, "Missing jab sound on contact")
	_check(Engine.time_scale == scale_before and not paused, "Hitstop paused the whole game")
	var frozen := actor.action_timer
	await physics_frame
	_check(is_equal_approx(frozen, actor.action_timer), "Hitstop did not hold the contact pose")
	await _frames(24)
	_check(first.hp == 93.0 and second.hp == 93.0, "Duplicate hit during recovery")
	_check(actor.active_action == "" and game.melee_cooldown <= 0 and not _impact(), "Attack failed to recover")

	# Late combo input should fire once, after cooldown, even if repeated.
	_aim()
	_check(game.perform_melee_combo() == "punch_2", "Second combo hit did not start")
	await _frames(12)
	_check(first.hp == 84.5 and game.melee_cooldown > 0, "Cross damage or cooldown changed")
	game.perform_melee_combo()
	game.perform_melee_combo()
	_check(actor.active_action == "punch_2", "Buffered kick cut the cooldown short")
	await _frames(8)
	_check(actor.active_action == "kick", "Late input did not queue a kick")
	await _frames(32)
	_check(first.hp == 72.0 and game.melee_combo_step == 0, "Buffered finisher damage or order wrong (hp=%s step=%d)" % [first.hp, game.melee_combo_step])
	_check(game._impact_sound.stream != null and game._impact_sound.stream != jab_sound, "Missing distinct kick sound")

	# A kick should interrupt a live wolf, but respect boss windup armor.
	_aim()
	var boss := _target(Vector3(1.8, 0, 0.9), true)
	for enemy in [first, boss]:
		enemy.hitstop_timer = 0
		enemy.stagger_timer = 0
		enemy.flinch_timer = 0
		enemy._move_vel = Vector3.ZERO
		enemy.state = "windup"
		enemy.telegraph = 0.65
		enemy.telegraph_total = 0.65
		enemy.set_physics_process(true)
	var before := first.global_position
	game.perform_action("kick")
	await _frames(11)
	_check(first.hp == 61.0 and first.state != "windup" and first.stagger_timer > 0, "Kick failed to interrupt wolf (hp=%s state=%s)" % [first.hp, first.state])
	_check(boss.hp == 89.0 and boss.state == "windup", "Boss windup armor or damage failed")
	await _frames(7)
	_check(first.global_position.x > before.x + 0.02, "Knockback did not push away from attacker")
	for enemy in [first, boss]:
		enemy.set_physics_process(false)
	await _frames(14)

	# Use a real layer-1 blocker. No contact flash, shake, hitstop or damage on a miss.
	_aim()
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.12, 4, 6)
	collision.shape = box
	wall.add_child(collision)
	game.add_child(wall)
	wall.global_position = start + Vector3(1.0, 1, 0)
	await _frames(2)
	var hp := second.hp
	game.perform_action("punch")
	await _frames(8)
	_check(second.hp == hp and not _impact() and game._shake_timer <= 0 and actor.hitstop_timer <= 0, "Hit through solid wall")
	wall.queue_free()
	await _frames(20)
	_aim()
	game.perform_action("kick")
	await _frames(2)
	game.use_gu(5)
	await _frames(12)
	_check(game.mobility.active() and second.hp == hp and not _impact(), "Stale ground kick resolved after takeoff")
	game.queue_free()
	await process_frame
	for message in errors:
		push_error(message)
	if errors.is_empty():
		print("PASS melee timing, multi-hit, escape, buffer, local hitstop, stagger, knockback, occlusion and takeoff")
	quit(0 if errors.is_empty() else 1)
