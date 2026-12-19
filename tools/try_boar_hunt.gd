extends SceneTree

# godot --script res://tools/try_boar_hunt.gd
# A disposable Chapter 2 entry point, even for players who already killed the king.
func _initialize() -> void:
	_start.call_deferred()

func _start() -> void:
	var game: Node = load("res://scenes/Main.tscn").instantiate()
	game.save_data.save_path = "user://hunt-preview-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	game.qa_mobility_session = true
	root.add_child(game)
	current_scene = game
	game.apply_dialog_choice("awaken")
	game.hud.close_modal()
	for enemy in game.active_enemies:
		if enemy.spec.id != "boss_thiet_bi_tru_vuong":
			continue
		var start: Vector3 = enemy.position + Vector3.BACK * 7.0
		start.y = game.world.get_walkable_height(start.x, start.z)
		game.player.position = start
		game.player.face_aim(Vector3.FORWARD)
		game._snap_camera_to_player()
		game._update_zone_banner()
		game.hud.show_message("Trận thử · Không lưu tiến độ")
		game.hud._process(0.0)
		paused = true
		var begin: Button = game.hud._button("Bắt đầu săn Thiết Bì Trư Vương", _begin)
		begin.process_mode = Node.PROCESS_MODE_ALWAYS
		game.hud.add_child(begin)
		begin.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		begin.position.y -= 92.0
		await begin.pressed
		game.hud.toast_timer = 0.01
		begin.queue_free()
		return
	push_error("Thiếu Thiết Bì Trư Vương ở Ngoại Trại")
	quit(1)

func _begin() -> void:
	paused = false
