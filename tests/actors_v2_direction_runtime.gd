extends SceneTree

# Actors v2 direction contract: moving in each of the 8 screen-space
# compass directions must play the matching walk row (face toward travel),
# and the wing/sword rig must stay glued to the body in every direction.
# Guards the v1 mirrored-yaw bug (E/W rows swapped in the pre-render).

const CASES: Array = [
	["S", Vector2(0, 1)], ["SE", Vector2(1, 1)], ["E", Vector2(1, 0)],
	["NE", Vector2(1, -1)], ["N", Vector2(0, -1)], ["NW", Vector2(-1, -1)],
	["W", Vector2(-1, 0)], ["SW", Vector2(-1, 1)],
]

func _initialize() -> void:
	call_deferred("_run_checks")

func _run_checks() -> void:
	var errors: Array[String] = []
	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	if main_scene == null:
		push_error("Main scene missing")
		quit(1)
		return
	var game: Node = main_scene.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	var p: Player021 = game.player
	if p == null:
		push_error("Player missing")
		quit(1)
		return
	# Touch mode: facing follows movement (desktop uses mouse aim instead).
	game.hud.touch_mode = true
	# Fixed open-ground start so the test does not depend on save position.
	game._open_area("dam_nguyet_quang", "from_west", true)
	await process_frame
	await physics_frame
	p.position = game.area.tile_world(Vector2i(30, 40))
	await physics_frame
	var home: Vector2 = p.position
	for entry in CASES:
		var dir_name: String = entry[0]
		var dir: Vector2 = (entry[1] as Vector2).normalized()
		p.position = home
		p.move_velocity = Vector2.ZERO
		game.hud.joystick.vector = dir
		for i in range(14):
			await physics_frame
		var moved: Vector2 = p.position - home
		if moved.dot(dir) < 4.0:
			errors.append("No travel toward %s (moved %s)" % [dir_name, moved])
		if p.sprite.animation != "walk_" + dir_name:
			errors.append("Moving %s plays %s" % [dir_name, p.sprite.animation])
		game.hud.joystick.vector = Vector2.ZERO
		for i in range(6):
			await physics_frame
		if p.sprite.animation != "idle_" + dir_name:
			errors.append("Stopping after %s plays %s" % [dir_name, p.sprite.animation])
	# Every hero/NPC state row exists for all 8 directions.
	for state in ["idle", "walk", "run", "punch", "kick", "cast", "hit",
			"death", "ride_idle", "ride_move", "fly_idle", "fly_move"]:
		for entry in CASES:
			if not p.sprite.sprite_frames.has_animation("%s_%s" % [state, entry[0]]):
				errors.append("Hero missing %s_%s" % [state, entry[0]])
	for role in ["elder", "guard", "merchant", "waiter", "cultivator",
			"smith", "villager", "female"]:
		var npc_sprite := DirectionSprite021.new()
		npc_sprite.setup_npc("res://assets/%s.png" % role)
		for state in ["idle", "walk", "run", "attack", "cast", "hit", "death"]:
			for entry in CASES:
				if not npc_sprite.sprite_frames.has_animation("%s_%s" % [state, entry[0]]):
					errors.append("NPC %s missing %s_%s" % [role, state, entry[0]])
		npc_sprite.free()
	# Wing rig: back and front layers share offset and frame in all dirs.
	var rig := MobilityVisual023.new()
	root.add_child(rig)
	await process_frame
	var front := AnimatedSprite2D.new()
	root.add_child(front)
	rig.bind_front_layer(front)
	for entry in CASES:
		var dir_name: String = entry[0]
		var dir: Vector2 = (entry[1] as Vector2).normalized()
		rig.animate("wings", dir_name, true, 0.6, dir)
		await process_frame
		rig.animate("wings", dir_name, true, 0.016, dir)
		if not rig.visual.visible or not front.visible:
			errors.append("Wings hidden facing %s" % dir_name)
		if rig.visual.offset.distance_to(front.offset) > 0.01:
			errors.append("Wing layers misaligned facing %s: %s vs %s" % [
				dir_name, rig.visual.offset, front.offset])
		if rig.visual.animation != "move_" + dir_name:
			errors.append("Wings facing %s play %s" % [dir_name, rig.visual.animation])
		if front.animation != rig.visual.animation or front.frame != rig.visual.frame:
			errors.append("Wing front layer out of sync facing %s" % dir_name)
		# Root seam stays behind the shoulder line, never at the feet.
		if rig.visual.offset.y > -40.0:
			errors.append("Wing root too low facing %s: %s" % [dir_name, rig.visual.offset])
	for entry in CASES:
		var dir_name: String = entry[0]
		rig.animate("sword", dir_name, true, 0.6, (entry[1] as Vector2).normalized())
		await process_frame
		rig.animate("sword", dir_name, true, 0.016, (entry[1] as Vector2).normalized())
		if rig.visual.animation != "move_" + dir_name:
			errors.append("Sword facing %s plays %s" % [dir_name, rig.visual.animation])
	rig.free()
	front.free()
	if errors.is_empty():
		print("ACTORS V2 DIRECTION RUNTIME PASS")
		quit(0)
	else:
		for error in errors:
			push_error(error)
		quit(1)
