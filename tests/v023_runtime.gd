extends SceneTree

# Run only with an installed Godot 4 editor/binary:
# godot --headless --path . --script res://tests/v023_runtime.gd
# This test does not open or modify the player's save file.
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_test")

func verify(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("FAIL: " + message)
	else:
		print("PASS: " + message)

func _test() -> void:
	var safe: AreaView021 = AreaView021.new()
	get_root().add_child(safe)
	verify(safe.load_map("co_nguyet_trai"), "load safe village")
	verify(not safe.allows_aerial(), "cannot fly inside safe village")
	var forest: AreaView021 = AreaView021.new()
	get_root().add_child(forest)
	verify(forest.load_map("ngoai_trai"), "load forest")
	verify(forest.allows_aerial(), "forest supports tagged aerial travel")
	var water_found: bool = false
	for y in range(forest.map_height):
		for x in range(forest.map_width):
			var pos: Vector2i = Vector2i(x, y)
			if forest.tile_char(pos) == "W":
				water_found = true
				var on_stream: Vector2 = forest.tile_world(pos)
				verify(not forest.is_walkable_world(on_stream), "water blocks on foot")
				verify(forest.is_walkable_world(on_stream, "wings"), "wings fly over stream")
				break
		if water_found:
			break
	verify(water_found, "water actually present on forest map")
	verify(not forest.is_walkable_tile(Vector2i(-1, 20), "wings"), "flight does not cross map borders")
	var model: MobilityController023 = MobilityController023.new()
	var stone: Vector2 = forest.spawn_point()
	verify(model.launch("sword_flight", {"flight_duration": 5.2, "flight_upkeep": 0.0}, forest, stone), "launch sword")
	verify(model.mode == "sword" and model.speed() > 250.0, "sword distinct fast speed")
	verify(not model.launch("wing_flight", {"flight_duration": 12.0}, forest, stone), "prevent overlapping flight")
	model.end("test", forest, stone)
	verify(model.launch("wing_flight", {"flight_duration": 12.0, "flight_upkeep": 0.85}, forest, stone), "launch wing")
	verify(model.mode == "wings" and model.speed() < 200.0 and model.flight_upkeep > 0.0, "wings sustain and drain essence")
	var bank: DirectionSprite021 = DirectionSprite021.new()
	get_root().add_child(bank)
	bank.setup_npc("villager.png")
	verify(bank.sprite_frames.has_animation("walk_W"), "NPC left-facing atlas")
	bank.setup_wolf_variant("wolf_king")
	verify(bank.sprite_frames.has_animation("attack_NE"), "boss diagonal attack atlas")
	bank.setup_boar()
	verify(bank.sprite_frames.has_animation("charge_SW"), "boar eight-view charge")
	safe.queue_free()
	forest.queue_free()
	bank.queue_free()
	if failures.is_empty():
		print("V023 RUNTIME PASS")
		quit(0)
	else:
		print("V023 RUNTIME FAILED: ", failures)
		quit(1)
