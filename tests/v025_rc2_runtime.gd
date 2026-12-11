extends SceneTree
# Optional Godot-native smoke test:
#   godot --headless --path <project-dir> --script res://tests/v025_rc2_runtime.gd
# Not executed in the source packaging environment (no Godot binary).

func _initialize() -> void:
	call_deferred("_run_smoke")

func _run_smoke() -> void:
	var failures: Array[String] = []
	var actor: Player021 = Player021.new()
	get_root().add_child(actor)
	await process_frame
	if actor.sprite == null or actor.wing_front == null:
		failures.append("Player rig did not instantiate")
	else:
		for facing in ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]:
			for state in ["idle", "walk", "run", "fly_idle", "fly_move", "ride_idle", "ride_move"]:
				var key: String = state + "_" + facing
				if not actor.sprite.sprite_frames.has_animation(key):
					failures.append("Missing animation: " + key)
		actor.mobility_visual.animate("wings", "E", true, 0.1)
		if not actor.wing_front.visible:
			failures.append("Foreground wing layer not visible in air")
		actor.mobility_visual.animate("ground", "E", false, 1.0)
		actor.mobility_visual.animate("ground", "E", false, 0.1)
		if actor.wing_front.visible:
			failures.append("Wing layer persisted after landing")
	if failures.is_empty():
		print("RC2 native smoke PASS: atlas, rig, basic mode transitions")
	else:
		for message in failures:
			push_error(message)
		print("RC2 native smoke FAIL: " + str(failures.size()))
	quit(0 if failures.is_empty() else 1)
